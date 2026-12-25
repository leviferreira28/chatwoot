// Agents imported from a spreadsheet saved as CSV (Excel and Google Sheets both export it):
// Nome*, E-mail*, Perfil* (agente or administrador), Times (names split by ";" or "|") and the
// softphone extension: Ramal (SIP user) and Senha do ramal, both or neither
export const TEMPLATE_HEADER = [
  'Nome',
  'E-mail',
  'Perfil',
  'Times',
  'Ramal',
  'Senha do ramal',
];
export const TEMPLATE_EXAMPLE = [
  'Maria Souza',
  'maria@kznet.com.br',
  'agente',
  'Suporte|Financeiro',
  '100',
  'senha-do-ramal',
];
export const MAX_ROWS = 200;
// Byte order mark: tells Excel the file is UTF-8, so accents open right
const BOM = '\uFEFF';

const ROLES = {
  agente: 'agent',
  agent: 'agent',
  atendente: 'agent',
  administrador: 'administrator',
  admin: 'administrator',
  administrator: 'administrator',
};
const EMAIL_PATTERN = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const normalize = text =>
  (text || '').normalize('NFD').replace(/[̀-ͯ]/g, '').trim().toLowerCase();

// Excel in Portuguese saves with ";", others with "," or tabs
const detectDelimiter = headerLine =>
  [';', '\t', ','].find(delimiter => headerLine.includes(delimiter)) || ',';

const parseLine = (line, delimiter) => {
  const fields = [];
  let field = '';
  let quoted = false;
  for (let index = 0; index < line.length; index += 1) {
    const char = line[index];
    if (quoted && char === '"' && line[index + 1] === '"') {
      field += '"';
      index += 1;
    } else if (char === '"') {
      quoted = !quoted;
    } else if (char === delimiter && !quoted) {
      fields.push(field.trim());
      field = '';
    } else {
      field += char;
    }
  }
  fields.push(field.trim());
  return fields;
};

export const templateCsv = () =>
  `${BOM}${[TEMPLATE_HEADER, TEMPLATE_EXAMPLE].map(row => row.join(';')).join('\r\n')}\r\n`;

// Rows as { line, name, email, role, teams }, skipping the header and blank lines
export const parseAgentSheet = text => {
  const lines = text
    .replace(BOM, '')
    .split(/\r?\n/)
    .filter(line => line.trim());
  if (!lines.length) return [];
  const delimiter = detectDelimiter(lines[0]);
  return lines.slice(1).map((line, index) => {
    const [
      name = '',
      email = '',
      role = '',
      teams = '',
      sipUsername = '',
      sipPassword = '',
    ] = parseLine(line, delimiter);
    return {
      line: index + 2,
      name,
      email,
      role,
      teams,
      sipUsername,
      sipPassword,
    };
  });
};

// Each row with the agent to create and what is wrong with it (error keys)
export const validateAgentRows = (rows, { existingEmails, teams }) => {
  const known = new Set(existingEmails.map(normalize));
  const seen = new Set();
  const teamsByName = new Map(teams.map(team => [normalize(team.name), team]));

  return rows.map(row => {
    const errors = [];
    const email = normalize(row.email);
    const role = ROLES[normalize(row.role)];
    const teamNames = row.teams
      .split(/[|;,]/)
      .map(name => name.trim())
      .filter(Boolean);
    const sipUsername = (row.sipUsername || '').trim();
    const sipPassword = row.sipPassword || '';
    const unknownTeams = teamNames.filter(
      name => !teamsByName.has(normalize(name))
    );

    if (!row.name.trim()) errors.push('NAME_MISSING');
    if (!email) errors.push('EMAIL_MISSING');
    else if (!EMAIL_PATTERN.test(email)) errors.push('EMAIL_INVALID');
    else if (known.has(email)) errors.push('EMAIL_EXISTS');
    else if (seen.has(email)) errors.push('EMAIL_REPEATED');
    if (!role) errors.push('ROLE_INVALID');
    if (unknownTeams.length) errors.push('TEAM_UNKNOWN');
    if (sipUsername && !sipPassword) errors.push('SIP_PASSWORD_MISSING');
    if (!sipUsername && sipPassword) errors.push('SIP_USERNAME_MISSING');
    seen.add(email);

    return {
      line: row.line,
      name: row.name.trim(),
      email,
      role,
      teamIds: teamNames
        .map(name => teamsByName.get(normalize(name))?.id)
        .filter(Boolean),
      teamNames,
      unknownTeams,
      sipUsername,
      sipPassword,
      errors,
    };
  });
};
