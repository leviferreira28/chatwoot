// Interactive WhatsApp messages an agent can send. Buttons and lists are Chatwoot's
// input_select (WhatsApp shows up to 3 options as buttons, more as a list); the others
// travel in content_attributes.kz_interactive.
export const INTERACTIVE_TYPES = [
  'buttons',
  'list',
  'cta_url',
  'location',
  'location_request',
];
export const MAX_BUTTONS = 3;
export const MAX_LIST_ITEMS = 10;
export const BUTTON_TITLE_LENGTH = 20;
export const LIST_TITLE_LENGTH = 24;

const cleanOptions = options =>
  options
    .map(option => ({
      title: option.title.trim(),
      description: option.description?.trim() || '',
    }))
    .filter(option => option.title);

export const isInteractiveReady = (type, form) => {
  if (type === 'buttons' || type === 'list') {
    return form.body.trim() && cleanOptions(form.options).length > 0;
  }
  if (type === 'cta_url') {
    return (
      form.body.trim() && form.label.trim() && /^https?:\/\//.test(form.url)
    );
  }
  if (type === 'location') {
    return form.latitude !== '' && form.longitude !== '';
  }
  return !!form.body.trim();
};

export const buildInteractivePayload = (type, form) => {
  if (type === 'buttons' || type === 'list') {
    const items = cleanOptions(form.options).map(option => ({
      title: option.title,
      value: option.title,
      ...(type === 'list' && option.description
        ? { description: option.description }
        : {}),
    }));
    return {
      content: form.body.trim(),
      contentType: 'input_select',
      contentAttributes: { items },
    };
  }
  const interactiveByType = {
    cta_url: { type, label: form.label.trim(), url: form.url.trim() },
    location: {
      type,
      latitude: form.latitude,
      longitude: form.longitude,
      name: form.name.trim(),
      address: form.address.trim(),
    },
    location_request: { type },
  };
  const locationText = [form.name.trim(), form.address.trim()]
    .filter(Boolean)
    .join(' - ');
  return {
    content:
      type === 'location'
        ? locationText || `${form.latitude}, ${form.longitude}`
        : form.body.trim(),
    contentType: 'text',
    contentAttributes: { kz_interactive: interactiveByType[type] },
  };
};
