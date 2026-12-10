import { copilotProvider, COPILOT_PROVIDERS } from '../copilotProviders';

describe('copilotProvider', () => {
  it('returns the chosen provider and falls back to OpenAI', () => {
    expect(copilotProvider('anthropic')).toBe(COPILOT_PROVIDERS.anthropic);
    expect(copilotProvider('unknown')).toBe(COPILOT_PROVIDERS.openai);
  });
});
