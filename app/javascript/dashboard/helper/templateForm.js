// The "Criar modelo" form of Settings › Modelos: its empty state, the variables in a text and
// how a template looks with its examples filled in (for the preview).
export const TEMPLATE_CATEGORIES = ['UTILITY', 'MARKETING'];
export const HEADER_FORMATS = ['NONE', 'TEXT', 'IMAGE', 'VIDEO', 'DOCUMENT'];
export const BUTTON_TYPES = ['QUICK_REPLY', 'URL', 'PHONE_NUMBER', 'COPY_CODE'];
export const HEADER_FILE_TYPES = {
  IMAGE: 'image/jpeg,image/png',
  VIDEO: 'video/mp4',
  DOCUMENT: 'application/pdf',
};
export const LIMITS = { body: 1024, header: 60, footer: 60, button: 25 };

export const emptyTemplateForm = () => ({
  name: '',
  category: 'UTILITY',
  language: 'pt_BR',
  header_format: 'NONE',
  header_text: '',
  header_example: '',
  body: '',
  body_examples: [],
  footer: '',
  buttons: [],
});

export const emptyButton = type => ({
  type,
  text: '',
  url: '',
  url_example: '',
  phone_number: '',
  code: '',
});

const VARIABLE = /\{\{(\d+)\}\}/g;

// Numbers of the variables in a text, in order and without repeats: "{{1}} e {{2}}" → [1, 2]
export const variablesOf = text =>
  [
    ...new Set(
      [...(text || '').matchAll(VARIABLE)].map(match => Number(match[1]))
    ),
  ].sort((first, second) => first - second);

// The next variable to insert in the body
export const nextVariable = text => {
  const numbers = variablesOf(text);
  return `{{${numbers.length ? Math.max(...numbers) + 1 : 1}}}`;
};

// The text with each variable replaced by its example, as the customer would read it
export const fillExamples = (text, examples = []) =>
  (text || '').replace(
    VARIABLE,
    (whole, number) => examples[Number(number) - 1] || whole
  );

// A name Meta accepts, from what the agent typed: "Aviso de manutenção" → "aviso_de_manutencao"
export const templateName = text =>
  (text || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 512);

// The form filled with an AI draft (or a saved submission), keeping only known fields
export const formFrom = draft => {
  const form = { ...emptyTemplateForm(), ...draft };
  form.name = templateName(form.name);
  form.category = TEMPLATE_CATEGORIES.includes(
    String(form.category).toUpperCase()
  )
    ? String(form.category).toUpperCase()
    : 'UTILITY';
  form.header_format = HEADER_FORMATS.includes(form.header_format)
    ? form.header_format
    : 'NONE';
  form.body_examples = Array.isArray(form.body_examples)
    ? form.body_examples.map(String)
    : [];
  form.buttons = (Array.isArray(form.buttons) ? form.buttons : [])
    .filter(button => BUTTON_TYPES.includes(button?.type))
    .map(button => ({ ...emptyButton(button.type), ...button }));
  delete form.notes;
  return form;
};
