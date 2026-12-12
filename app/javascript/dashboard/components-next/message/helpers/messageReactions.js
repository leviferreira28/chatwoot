// Reactions an agent sent through WhatsApp are stored as their own messages (kz_interactive
// type "reaction" pointing at the target's WhatsApp id). The conversation shows them on the
// target bubble instead. WhatsApp keeps one reaction per sender, so the latest one wins.
const reactionData = message => {
  const data = message.contentAttributes?.kzInteractive;
  if (data?.type !== 'reaction' || !data.messageId) return null;
  return data;
};

// A failed reaction stays a bubble so its error and retry are visible.
export const isFoldedReaction = message =>
  Boolean(reactionData(message)) && message.status !== 'failed';

export const reactionsBySourceId = messages => {
  const reactions = {};
  messages.forEach(message => {
    if (!isFoldedReaction(message)) return;
    const { messageId } = reactionData(message);
    const current = reactions[messageId];
    if (!current || message.createdAt >= current.createdAt) {
      reactions[messageId] = {
        emoji: message.content || '',
        createdAt: message.createdAt,
      };
    }
  });
  return Object.fromEntries(
    Object.entries(reactions)
      .filter(([, reaction]) => reaction.emoji)
      .map(([sourceId, reaction]) => [sourceId, reaction.emoji])
  );
};
