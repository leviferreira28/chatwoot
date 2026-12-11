// What an agent's interactive WhatsApp message looks like to the customer, for the
// conversation screen: PIX with the amount and copy button, link button, location,
// location request, and Chatwoot's input_select as reply buttons (up to 3) or a list.
const MAX_REPLY_BUTTONS = 3;

const mapsUrl = (latitude, longitude) =>
  `https://maps.google.com/?q=${latitude},${longitude}`;

const selectView = (content, contentAttributes) => {
  const items = contentAttributes?.items ?? [];
  if (!items.length || contentAttributes?.submittedValues?.length) return null;

  return {
    type: items.length > MAX_REPLY_BUTTONS ? 'list' : 'buttons',
    body: content,
    options: items.map(item => item.title),
  };
};

export const buildInteractiveView = ({
  content,
  contentType,
  contentAttributes,
  isOutgoing,
}) => {
  if (!isOutgoing) return null;
  if (contentType === 'input_select') {
    return selectView(content, contentAttributes);
  }

  const data = contentAttributes?.kzInteractive;
  if (!data) return null;

  if (data.type === 'pix' && data.code) {
    return {
      type: 'pix',
      body: data.body || content,
      code: data.code,
      amount: Number(data.amount) || 0,
    };
  }
  if (data.type === 'cta_url') {
    return { type: 'cta_url', body: content, label: data.label, url: data.url };
  }
  if (data.type === 'location') {
    return {
      type: 'location',
      body: content,
      url: mapsUrl(data.latitude, data.longitude),
    };
  }
  if (data.type === 'location_request') {
    return { type: 'location_request', body: content };
  }
  return null;
};

export const formatPixAmount = amount =>
  new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' }).format(
    amount
  );
