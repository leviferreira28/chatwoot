import { isFoldedReaction, reactionsBySourceId } from '../messageReactions';

const reaction = (id, target, emoji, createdAt, status = 'sent') => ({
  id,
  content: emoji,
  status,
  createdAt,
  contentAttributes: { kzInteractive: { type: 'reaction', messageId: target } },
});

describe('messageReactions', () => {
  it('folds sent reactions and keeps failed ones as bubbles', () => {
    expect(isFoldedReaction(reaction(1, 'wamid.A', '👍', 10))).toBe(true);
    expect(isFoldedReaction(reaction(2, 'wamid.A', '👍', 10, 'failed'))).toBe(
      false
    );
    expect(isFoldedReaction({ id: 3, content: 'Oi', status: 'sent' })).toBe(
      false
    );
  });

  it('maps each target to the latest reaction', () => {
    const messages = [
      reaction(1, 'wamid.A', '👍', 10),
      reaction(2, 'wamid.A', '❤️', 20),
      reaction(3, 'wamid.B', '😂', 15),
      reaction(4, 'wamid.C', '🙏', 30, 'failed'),
    ];
    expect(reactionsBySourceId(messages)).toEqual({
      'wamid.A': '❤️',
      'wamid.B': '😂',
    });
  });

  it('drops a target whose latest reaction removed the emoji', () => {
    const messages = [
      reaction(1, 'wamid.A', '👍', 10),
      reaction(2, 'wamid.A', '', 20),
    ];
    expect(reactionsBySourceId(messages)).toEqual({});
  });
});
