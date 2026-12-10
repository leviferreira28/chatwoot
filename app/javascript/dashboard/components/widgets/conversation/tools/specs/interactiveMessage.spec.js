import {
  buildInteractivePayload,
  isInteractiveReady,
} from '../interactiveMessage';

const form = overrides => ({
  body: 'Escolha uma opção',
  options: [{ title: 'Financeiro' }, { title: ' ' }, { title: 'Suporte' }],
  label: '',
  url: '',
  latitude: '',
  longitude: '',
  name: '',
  address: '',
  ...overrides,
});

describe('interactiveMessage', () => {
  it('builds buttons as input_select without empty options', () => {
    expect(buildInteractivePayload('buttons', form())).toEqual({
      content: 'Escolha uma opção',
      contentType: 'input_select',
      contentAttributes: {
        items: [
          { title: 'Financeiro', value: 'Financeiro' },
          { title: 'Suporte', value: 'Suporte' },
        ],
      },
    });
  });

  it('builds a link button and requires a web address', () => {
    const link = form({ label: 'Abrir', url: 'https://kznet.com.br' });

    expect(isInteractiveReady('cta_url', link)).toBe(true);
    expect(
      isInteractiveReady('cta_url', form({ label: 'Abrir', url: 'kznet' }))
    ).toBe(false);
    expect(buildInteractivePayload('cta_url', link).contentAttributes).toEqual({
      kz_interactive: {
        type: 'cta_url',
        label: 'Abrir',
        url: 'https://kznet.com.br',
      },
    });
  });
});
