import { buildConversationHtml } from '../conversationExport';

describe('buildConversationHtml', () => {
  it('lists the messages with their authors and escapes the content', () => {
    const html = buildConversationHtml({
      title: 'Conversa #7',
      subtitle: 'Levi',
      contactName: 'Levi',
      labels: { agent: 'Atendente', note: 'nota' },
      messages: [
        { id: 1, message_type: 0, content: 'Oi <b>', created_at: 1700000000 },
        {
          id: 2,
          message_type: 1,
          content: 'Olá',
          created_at: 1700000060,
          sender: { name: 'Ana' },
        },
        {
          id: 3,
          message_type: 2,
          content: 'Atribuída',
          created_at: 1700000070,
        },
      ],
    });
    expect(html).toContain('Oi &lt;b&gt;');
    expect(html).toContain('Ana');
    expect(html).toContain('class="activity"');
    expect(html).toContain('<title>Conversa #7</title>');
  });
});
