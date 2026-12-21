// The model picker of an agent: labels on the model list and the suggested fallbacks.
// Labels come from the model names, as the services don't say which model is fast or smart.

export const MAX_FALLBACKS = 3;
// How much an OpenAI model thinks before answering; low is what the n8n agents used
export const REASONING_EFFORTS = ['none', 'low', 'medium', 'high'];
export const DEFAULT_REASONING_EFFORT = 'low';
export const usesReasoning = credential => credential?.provider === 'openai';
// Models chosen for conversation with tools, at a fair price
export const RECOMMENDED_MODELS = ['gemini-3.8-flash', 'deepseek-chat'];

// Whole parts of the name only ("gemini" is not "mini"); 8b is small, 70b is large
const part = words => new RegExp(`(^|[-_.:/])(${words})($|[-_.:/])`);
const TAG_PATTERNS = [
  ['fast', part('lite|mini|nano|haiku|instant|small|[1-9]b')],
  ['smart', part('pro|opus|reasoner|sonnet|large|thinking|\\d{2,}b')],
];

export const tagsOf = model => {
  const tags = RECOMMENDED_MODELS.includes(model) ? ['recommended'] : [];
  const match = TAG_PATTERNS.find(([, pattern]) => pattern.test(model));
  if (match) tags.push(match[0]);
  return tags;
};

// Recommended first, then by name
export const sortModels = models => {
  const rank = model => (RECOMMENDED_MODELS.includes(model) ? 0 : 1);
  return [...models].sort(
    (first, second) => rank(first) - rank(second) || first.localeCompare(second)
  );
};

// The model a credential starts with: a recommended one it has, else its default, else the first
export const startingModel = (credential, models) =>
  models.find(model => RECOMMENDED_MODELS.includes(model)) ||
  credential.default_model ||
  models[0] ||
  '';

// Fallbacks for a main choice: another service first (an outage doesn't take both down),
// then a light model of the same key
export const suggestFallbacks = ({ main, credentials, modelsOf }) => {
  const mainCredential = credentials.find(
    item => item.id === main.credential_id
  );
  if (!mainCredential) return [];

  const suggestions = [];
  const other = credentials.find(
    item => item.provider !== mainCredential.provider
  );
  if (other) {
    const model = startingModel(other, modelsOf(other.id));
    if (model) suggestions.push({ credential_id: other.id, model });
  }
  const light = modelsOf(mainCredential.id).find(
    model => model !== main.model && tagsOf(model).includes('fast')
  );
  if (light)
    suggestions.push({ credential_id: mainCredential.id, model: light });

  return suggestions.slice(0, MAX_FALLBACKS);
};
