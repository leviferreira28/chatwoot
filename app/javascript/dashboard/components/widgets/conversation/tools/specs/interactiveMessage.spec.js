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

  it('builds a location request from the body alone, as the ⋮ menu sends it', () => {
    expect(
      buildInteractivePayload('location_request', {
        body: 'Envie sua localização',
      })
    ).toEqual({
      content: 'Envie sua localização',
      contentType: 'text',
      contentAttributes: { kz_interactive: { type: 'location_request' } },
    });
  });

  it('builds a store location without an address', () => {
    expect(
      buildInteractivePayload('location', {
        latitude: -12.97,
        longitude: -38.5,
        name: 'Loja Centro',
      })
    ).toEqual({
      content: 'Loja Centro',
      contentType: 'text',
      contentAttributes: {
        kz_interactive: {
          type: 'location',
          latitude: -12.97,
          longitude: -38.5,
          name: 'Loja Centro',
          address: '',
        },
      },
    });
  });
});
