<script setup>
import { computed, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';

// Colleagues who accepted an invitation to the conversation, shown in its header. Whoever owns the
// conversation (or an admin) ends an invitation; the guest can leave by themselves.
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const store = useStore();
const { isAdmin } = useAdmin();
const currentUserId = useMapGetter('getCurrentUserID');

const assigneeId = computed(() => props.conversation.meta?.assignee?.id);
const participants = computed(
  () =>
    store.getters['conversationWatchers/getByConversationId'](
      props.conversation.id
    ) || []
);
// Every agent the conversation was ever assigned to stays a participant (it keeps
// following it), so a guest is only who accepted an invitation and is not the assignee
const invitedIds = computed(
  () => props.conversation.additional_attributes?.invited_agent_ids || []
);
const guests = computed(() =>
  participants.value.filter(
    participant =>
      participant.id !== assigneeId.value &&
      invitedIds.value.includes(participant.id)
  )
);
const canEndInvites = computed(
  () => isAdmin.value || assigneeId.value === currentUserId.value
);

const updateParticipants = async (userIds, message) => {
  try {
    await store.dispatch('conversationWatchers/update', {
      conversationId: props.conversation.id,
      userIds,
    });
    useAlert(message);
  } catch (error) {
    useAlert(t('PARTICIPANTS.ERROR'));
  }
};

const remove = guest =>
  updateParticipants(
    participants.value.map(item => item.id).filter(id => id !== guest.id),
    guest.id === currentUserId.value
      ? t('PARTICIPANTS.LEFT')
      : t('PARTICIPANTS.ENDED', { name: guest.name })
  );

watch(
  () => props.conversation.id,
  conversationId => {
    if (conversationId) {
      store.dispatch('conversationWatchers/show', { conversationId });
    }
  },
  { immediate: true }
);
</script>

<template>
  <div v-show="guests.length" class="flex items-center gap-1 min-w-0">
    <span
      v-for="guest in guests"
      :key="guest.id"
      class="inline-flex items-center flex-shrink-0 gap-0.5 ps-1.5 pe-0.5 py-px rounded-md bg-n-violet-3 text-n-violet-11 text-xxs font-medium"
    >
      <span class="i-lucide-user-plus size-3" />
      {{ $t('PARTICIPANTS.GUEST', { name: guest.name }) }}
      <button
        v-if="guest.id === currentUserId"
        v-tooltip.top="$t('PARTICIPANTS.LEAVE')"
        type="button"
        class="grid place-content-center size-4 rounded hover:bg-n-violet-5"
        :aria-label="$t('PARTICIPANTS.LEAVE')"
        @click="remove(guest)"
      >
        <span class="i-lucide-log-out size-3" />
      </button>
      <button
        v-else-if="canEndInvites"
        v-tooltip.top="$t('PARTICIPANTS.END')"
        type="button"
        class="grid place-content-center size-4 rounded hover:bg-n-violet-5"
        :aria-label="$t('PARTICIPANTS.END')"
        @click="remove(guest)"
      >
        <span class="i-lucide-x size-3" />
      </button>
    </span>
  </div>
</template>
