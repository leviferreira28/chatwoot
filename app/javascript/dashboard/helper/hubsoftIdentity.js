// Registration data from HubSoft that the agent asks the customer to confirm who they are
export const IDENTITY_FIELDS = [
  'birth_date',
  'mother_name',
  'father_name',
  'rg',
];

const ISO_DATE = /^(\d{4})-(\d{2})-(\d{2})/;

// HubSoft sends dates as 1990-05-20 (sometimes with the time); agents read 20/05/1990
export const formatIdentityValue = (field, value) => {
  if (field !== 'birth_date') return value;
  const match = String(value).match(ISO_DATE);
  return match ? `${match[3]}/${match[2]}/${match[1]}` : value;
};

export const identityRows = identity =>
  IDENTITY_FIELDS.filter(field => identity?.[field]).map(field => ({
    field,
    value: formatIdentityValue(field, identity[field]),
  }));
