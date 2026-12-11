import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import ConversationToolsAPI from 'dashboard/api/conversationTools';

// Return to the queue (of the team the conversation first came to) and hand to the bot,
// from the header shortcuts and from the "..." menu
export function useConversationQueueActions() {
  const { t } = useI18n();
  const store = useStore();

  const returnToQueue = async conversation => {
    try {
      await ConversationToolsAPI.returnToQueue(conversation.id);
      useAlert(t('CONVERSATION_TOOLS.MENU.RETURNED_TO_QUEUE'));
    } catch (error) {
      useAlert(t('CONVERSATION_TOOLS.MENU.RETURN_TO_QUEUE_ERROR'));
    }
  };

  // The bot (n8n/AI) answers the pending conversations, like the Automação tab
  const handToBot = async conversation => {
    if (conversation.meta?.assignee) {
      await store.dispatch('assignAgent', {
        conversationId: conversation.id,
        agentId: null,
      });
    }
    await store.dispatch('toggleStatus', {
      conversationId: conversation.id,
      status: 'pending',
    });
    useAlert(t('CONVERSATION_TOOLS.MENU.HANDED_TO_BOT'));
  };

  return { returnToQueue, handToBot };
}
