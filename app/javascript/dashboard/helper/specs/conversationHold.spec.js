import { conversationHold } from '../conversationHold';

describe('conversationHold', () => {
  it('reads the hold from the conversation attributes', () => {
    const hold = { reason: 'Aguardando técnico', at: 1 };
    expect(
      conversationHold({ additional_attributes: { on_hold: hold } })
    ).toEqual(hold);
    expect(conversationHold({ additional_attributes: {} })).toBeNull();
    expect(conversationHold(null)).toBeNull();
  });
});
