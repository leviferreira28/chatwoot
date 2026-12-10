// Text sent to the private chat when an agent forwards customer messages there: who
// wrote each message and, for files, their links
export const FORWARDABLE_TYPES = [0, 1]; // incoming, outgoing

export const isForwardable = message =>
  FORWARDABLE_TYPES.includes(message.message_type) && !message.private;

export const privateChatText = (messages, contactName) =>
  messages
    .map(message => {
      const author =
        message.message_type === 0 ? contactName : message.sender?.name || '';
      const files = (message.attachments || [])
        .map(attachment => attachment.data_url)
        .filter(Boolean);
      const lines = [message.content, ...files].filter(Boolean).join('\n');
      return author ? `${author}: ${lines}` : lines;
    })
    .join('\n\n');
