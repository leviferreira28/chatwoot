import { isForwardable, privateChatText } from '../forwardMessages';

describe('forwardMessages', () => {
  it('only forwards customer and agent messages that are not private notes', () => {
    expect(isForwardable({ message_type: 0, private: false })).toBe(true);
    expect(isForwardable({ message_type: 1, private: true })).toBe(false);
    expect(isForwardable({ message_type: 2, private: false })).toBe(false);
  });

  it('writes who said what, with file links', () => {
    const messages = [
      { message_type: 0, content: 'Minha internet caiu' },
      {
        message_type: 1,
        content: 'Segue o boleto',
        sender: { name: 'Ana' },
        attachments: [{ data_url: 'https://kz/boleto.pdf' }],
      },
    ];

    expect(privateChatText(messages, 'Maria')).toBe(
      'Maria: Minha internet caiu\n\nAna: Segue o boleto\nhttps://kz/boleto.pdf'
    );
  });
});
