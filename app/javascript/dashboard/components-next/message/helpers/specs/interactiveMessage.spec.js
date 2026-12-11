import { buildInteractiveView, formatPixAmount } from '../interactiveMessage';

const PIX_CODE = '00020101021226950014br.gov.bcb.pix6304ABCD';

describe('buildInteractiveView', () => {
  it('shows a PIX with the text without the code and the amount', () => {
    const view = buildInteractiveView({
      content: `Fatura\n\n${PIX_CODE}`,
      contentType: 'text',
      contentAttributes: {
        kzInteractive: {
          type: 'pix',
          code: PIX_CODE,
          amount: 50,
          body: 'Use o botão abaixo',
        },
      },
      isOutgoing: true,
    });

    expect(view).toEqual({
      type: 'pix',
      body: 'Use o botão abaixo',
      code: PIX_CODE,
      amount: 50,
    });
  });

  it('shows up to 3 options as buttons and more as a list', () => {
    const attributes = count => ({
      items: Array.from({ length: count }, (_, index) => ({
        title: `Opção ${index + 1}`,
      })),
    });
    const view = count =>
      buildInteractiveView({
        content: 'Escolha',
        contentType: 'input_select',
        contentAttributes: attributes(count),
        isOutgoing: true,
      });

    expect(view(3).type).toBe('buttons');
    expect(view(4).type).toBe('list');
    expect(view(4).options).toHaveLength(4);
  });

  it('keeps the plain bubble for reactions, answered selects and incoming messages', () => {
    expect(
      buildInteractiveView({
        content: '👍',
        contentType: 'text',
        contentAttributes: { kzInteractive: { type: 'reaction' } },
        isOutgoing: true,
      })
    ).toBeNull();
    expect(
      buildInteractiveView({
        content: 'Escolha',
        contentType: 'input_select',
        contentAttributes: {
          items: [{ title: 'Sim' }],
          submittedValues: [{ title: 'Sim' }],
        },
        isOutgoing: true,
      })
    ).toBeNull();
    expect(
      buildInteractiveView({
        content: 'Oi',
        contentType: 'text',
        contentAttributes: { kzInteractive: { type: 'cta_url' } },
        isOutgoing: false,
      })
    ).toBeNull();
  });

  it('links a location to the map', () => {
    const view = buildInteractiveView({
      content: 'Loja',
      contentType: 'text',
      contentAttributes: {
        kzInteractive: { type: 'location', latitude: -12.2, longitude: -38.9 },
      },
      isOutgoing: true,
    });

    expect(view.url).toBe('https://maps.google.com/?q=-12.2,-38.9');
  });
});

describe('formatPixAmount', () => {
  it('formats in reais', () => {
    expect(formatPixAmount(50).replace(/\s/g, ' ')).toBe('R$ 50,00');
  });
});
