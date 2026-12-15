import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { useAccount } from 'dashboard/composables/useAccount';
import { useKzPermissions } from 'dashboard/composables/useKzPermissions';
import ConversationToolsAPI from 'dashboard/api/conversationTools';

export const LOYALTY_MARK_KEY = 'loyalty_mark';

// "Fidelizar cliente" (carteirização) in the conversation's ⋮ menu: with the account's loyalty
// period set, administrators, agents whose permission group has "Fidelizar", and (with no group)
// the conversation's agent when the account allows it, mark the customer to be kept for that
// agent when the conversation closes.
export function useCustomerLoyalty(conversation) {
  const { t } = useI18n();
  const store = useStore();
  const { isAdmin } = useAdmin();
  const { currentAccount } = useAccount();
  const { can, hasGroup } = useKzPermissions();
  const currentUserId = computed(() => store.getters.getCurrentUserID);

  const loyaltyDays = computed(
    () => currentAccount.value?.settings?.loyalty_days
  );

  const isMarked = computed(() =>
    Boolean(conversation.value?.additional_attributes?.[LOYALTY_MARK_KEY])
  );

  const canMark = computed(() => {
    const chat = conversation.value;
    const assigneeId = chat?.meta?.assignee?.id;
    if (!loyaltyDays.value || chat?.status !== 'open' || !assigneeId) {
      return false;
    }
    if (isAdmin.value) return true;
    // A permission group with "Fidelizar" keeps any customer
    if (hasGroup.value) return can('mark_loyalty');
    return (
      currentAccount.value?.settings?.agents_mark_loyalty === true &&
      assigneeId === currentUserId.value
    );
  });

  const toggleLoyalty = async () => {
    const chat = conversation.value;
    try {
      const { data } = isMarked.value
        ? await ConversationToolsAPI.unmarkLoyalty(chat.id)
        : await ConversationToolsAPI.markLoyalty(chat.id);
      await store.dispatch('updateConversation', {
        ...chat,
        additional_attributes: data.additional_attributes,
        updated_at: data.updated_at,
      });
      useAlert(
        data.additional_attributes?.[LOYALTY_MARK_KEY]
          ? t('CONVERSATION_QUEUE.LOYALTY.MARKED', {
              agent: chat.meta?.assignee?.name,
              days: loyaltyDays.value,
            })
          : t('CONVERSATION_QUEUE.LOYALTY.UNMARKED')
      );
    } catch (error) {
      useAlert(
        error?.response?.data?.error || t('CONVERSATION_QUEUE.LOYALTY.ERROR')
      );
    }
  };

  return { canMark, isMarked, toggleLoyalty };
}
