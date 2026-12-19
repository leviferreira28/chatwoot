import {
  sortModels,
  startingModel,
  suggestFallbacks,
  tagsOf,
} from '../modelChoice';

const gemini = { id: 1, provider: 'gemini', default_model: '' };
const deepseek = {
  id: 2,
  provider: 'deepseek',
  default_model: 'deepseek-chat',
};
const models = {
  1: ['gemini-3.5-flash-lite', 'gemini-3.8-flash', 'gemini-3.8-pro'],
  2: ['deepseek-chat', 'deepseek-reasoner'],
};
const modelsOf = id => models[id] || [];

describe('modelChoice', () => {
  it('labels models by their names', () => {
    expect(tagsOf('gemini-3.8-flash')).toEqual(['recommended']);
    expect(tagsOf('gemini-3.5-flash-lite')).toEqual(['fast']);
    expect(tagsOf('deepseek-reasoner')).toEqual(['smart']);
    expect(tagsOf('gpt-5-mini')).toEqual(['fast']);
    expect(tagsOf('llama-3.3-70b-versatile')).toEqual(['smart']);
    expect(tagsOf('some-model')).toEqual([]);
  });

  it('puts recommended models first', () => {
    expect(sortModels(models[1])[0]).toBe('gemini-3.8-flash');
  });

  it('starts a credential with a recommended model, else its default', () => {
    expect(startingModel(gemini, models[1])).toBe('gemini-3.8-flash');
    expect(startingModel({ default_model: 'x' }, ['a'])).toBe('x');
  });

  it('suggests another service first, then a light model of the same key', () => {
    const fallbacks = suggestFallbacks({
      main: { credential_id: 1, model: 'gemini-3.8-flash' },
      credentials: [gemini, deepseek],
      modelsOf,
    });

    expect(fallbacks).toEqual([
      { credential_id: 2, model: 'deepseek-chat' },
      { credential_id: 1, model: 'gemini-3.5-flash-lite' },
    ]);
  });

  it('suggests nothing without a main credential', () => {
    expect(
      suggestFallbacks({ main: {}, credentials: [gemini], modelsOf })
    ).toEqual([]);
  });
});
