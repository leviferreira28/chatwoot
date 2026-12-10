// Providers the copilot can use, with the address and model used when left blank.
// Keep in sync with Llm::CopilotEngine::PROVIDERS.
export const COPILOT_PROVIDERS = {
  openai: {
    label: 'OpenAI (ChatGPT)',
    base: 'https://api.openai.com/v1',
    model: 'gpt-4o-mini',
    keyHint: 'sk-…',
  },
  anthropic: {
    label: 'Anthropic (Claude)',
    base: 'https://api.anthropic.com',
    model: 'claude-haiku-4-5',
    keyHint: 'sk-ant-…',
  },
  gemini: {
    label: 'Google (Gemini)',
    base: 'https://generativelanguage.googleapis.com/v1beta',
    model: 'gemini-2.5-flash',
    keyHint: 'AIza…',
  },
  xai: {
    label: 'xAI (Grok)',
    base: 'https://api.x.ai/v1',
    model: 'grok-3-mini',
    keyHint: 'xai-…',
  },
  groq: {
    label: 'Groq',
    base: 'https://api.groq.com/openai/v1',
    model: 'llama-3.3-70b-versatile',
    keyHint: 'gsk_…',
  },
  deepseek: {
    label: 'DeepSeek',
    base: 'https://api.deepseek.com/v1',
    model: 'deepseek-chat',
    keyHint: 'sk-…',
  },
};

export const DEFAULT_COPILOT_PROVIDER = 'openai';

export const copilotProvider = key =>
  COPILOT_PROVIDERS[key] || COPILOT_PROVIDERS[DEFAULT_COPILOT_PROVIDER];
