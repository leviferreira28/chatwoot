// Opens one of the conversation tool dialogs from anywhere in the conversation (header
// menu, message menu); ConversationToolsHost listens and shows it
export const CONVERSATION_TOOL_EVENT = 'kznet:conversation-tool';

export const CONVERSATION_TOOLS = {
  INBOX_TRANSFER: 'inbox_transfer',
  SCHEDULE: 'schedule',
  INTERACTIVE: 'interactive',
  FORWARD: 'forward',
  AI_LOG: 'ai_log',
  ASK_AI: 'ask_ai',
  STARRED: 'starred',
  CLOSE: 'close',
  HOLD: 'hold',
  CALLBACK: 'callback',
  COLLEAGUES: 'colleagues',
};
