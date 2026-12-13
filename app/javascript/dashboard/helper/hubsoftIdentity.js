// Registration data from HubSoft that the agent asks the customer to confirm who they are:
// mother's name, birth date and CPF
export const IDENTITY_FIELDS = ['mother_name', 'birth_date', 'document'];

// 12345678901 → 123.456.789-01; a CNPJ or anything else stays as it came
const formatCpf = value => {
  const digits = String(value).replace(/\D/g, '');
  return digits.length === 11
    ? digits.replace(/(\d{3})(\d{3})(\d{3})(\d{2})/, '$1.$2.$3-$4')
    : value;
};

const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})/;

// HubSoft sends dates as 1990-05-20 (sometimes with the time); agents read 20/05/1990
export const formatIdentityValue = (field, value) => {
  if (field === 'document') return formatCpf(value);
  if (field !== 'birth_date') return value;
  const match = String(value).match(ISO_DATE);
  return match ? `${match[3]}/${match[2]}/${match[1]}` : value;
};

export const identityRows = identity =>
  IDENTITY_FIELDS.filter(field => identity?.[field]).map(field => ({
    field,
    value: formatIdentityValue(field, identity[field]),
  }));
