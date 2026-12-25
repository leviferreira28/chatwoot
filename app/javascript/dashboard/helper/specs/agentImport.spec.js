import {
  parseAgentSheet,
  templateCsv,
  validateAgentRows,
} from '../agentImport';

const teams = [
  { id: 1, name: 'Suporte' },
  { id: 2, name: 'Financeiro' },
];

describe('agentImport', () => {
  it('reads the template back with its example row', () => {
    expect(parseAgentSheet(templateCsv())).toEqual([
      {
        line: 2,
        name: 'Maria Souza',
        email: 'maria@kznet.com.br',
        role: 'agente',
        teams: 'Suporte|Financeiro',
        sipUsername: '100',
        sipPassword: 'senha-do-ramal',
      },
    ]);
  });

  it('takes the extension with its password, refusing one without the other', () => {
    const base = { name: 'Ana', role: 'agente', teams: '' };
    const rows = validateAgentRows(
      [
        {
          ...base,
          line: 2,
          email: 'a@k.com',
          sipUsername: ' 101 ',
          sipPassword: 'x',
        },
        {
          ...base,
          line: 3,
          email: 'b@k.com',
          sipUsername: '102',
          sipPassword: '',
        },
        {
          ...base,
          line: 4,
          email: 'c@k.com',
          sipUsername: '',
          sipPassword: 'x',
        },
      ],
      { existingEmails: [], teams }
    );
    expect(rows[0]).toMatchObject({
      sipUsername: '101',
      sipPassword: 'x',
      errors: [],
    });
    expect(rows[1].errors).toEqual(['SIP_PASSWORD_MISSING']);
    expect(rows[2].errors).toEqual(['SIP_USERNAME_MISSING']);
  });

  it('reads comma separated sheets with quoted fields', () => {
    const rows = parseAgentSheet(
      'Nome,E-mail,Perfil,Times\n"Souza, Maria",m@k.com,admin,"Suporte; Financeiro"\n\n'
    );
    expect(rows[0].name).toBe('Souza, Maria');
    expect(rows[0].teams).toBe('Suporte; Financeiro');
  });

  it('builds valid agents with roles and teams', () => {
    const [row] = validateAgentRows(
      [
        {
          line: 2,
          name: 'Ana',
          email: 'Ana@K.com ',
          role: 'Administrador',
          teams: 'suporte|Financeiro',
        },
      ],
      { existingEmails: [], teams }
    );
    expect(row).toMatchObject({
      email: 'ana@k.com',
      role: 'administrator',
      teamIds: [1, 2],
      errors: [],
    });
  });

  it('points out missing fields, invalid values, repeats and unknown teams', () => {
    const rows = validateAgentRows(
      [
        { line: 2, name: '', email: 'x', role: 'chefe', teams: 'Vendas' },
        { line: 3, name: 'Bia', email: 'old@k.com', role: 'agente', teams: '' },
        { line: 4, name: 'Cid', email: 'c@k.com', role: 'agente', teams: '' },
        { line: 5, name: 'Cid 2', email: 'C@k.com', role: 'agente', teams: '' },
      ],
      { existingEmails: ['old@k.com'], teams }
    );
    expect(rows[0].errors).toEqual([
      'NAME_MISSING',
      'EMAIL_INVALID',
      'ROLE_INVALID',
      'TEAM_UNKNOWN',
    ]);
    expect(rows[1].errors).toEqual(['EMAIL_EXISTS']);
    expect(rows[2].errors).toEqual([]);
    expect(rows[3].errors).toEqual(['EMAIL_REPEATED']);
  });
});
