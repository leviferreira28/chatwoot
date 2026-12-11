import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { useAccount } from 'dashboard/composables/useAccount';
import ConversationToolsAPI from 'dashboard/api/conversationTools';

// Return to the queue (of the team the conversation first came to) and hand to the bot,
// from the header shortcuts and from the "..." menu. Handing to the bot is a permission of
// the account (Configurações → Fluxo de Conversa): administrators always can, agents unless the
// account turned it off.
export function useConversationQueueActions() {
  const { t } = useI18n();
  const store = useStore();
  const { isAdmin } = useAdmin();
  const { currentAccount } = useAccount();

  const canHandToBot = computed(
    () =>
      isAdmin.value ||
      currentAccount.value?.settings?.agents_hand_to_bot !== false
  );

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

  return { returnToQueue, handToBot, canHandToBot };
}
