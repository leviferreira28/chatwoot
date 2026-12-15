<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './events';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import ColleagueInvitationsAPI from 'dashboard/api/colleagueInvitations';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "Convidar colega": invites colleagues into the conversation. Each one is warned and has to
// accept within the account's time (30 minutes unless changed) to join as a participant, who
// follows and helps without taking it over. The dialog also shows who is still to answer
// (to cancel) and who is already in (to remove). It opens from the header's ⋮ menu.
const props = defineProps({
  conversation: { type: Object, required: true },
});

const DEFAULT_MINUTES = 30;

const { t } = useI18n();
const store = useStore();
const { currentAccount } = useAccount();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');

const dialogRef = ref(null);
const search = ref('');
const selectedIds = ref([]);
const participants = ref([]);
const pending = ref([]);
const isSaving = ref(false);
const busyId = ref(null);

const minutes = computed(
  () =>
    currentAccount.value?.settings?.colleague_invite_minutes || DEFAULT_MINUTES
);
const assigneeId = computed(() => props.conversation.meta?.assignee?.id);
const unavailableIds = computed(() => [
  currentUserId.value,
  assigneeId.value,
  ...participants.value.map(participant => participant.id),
  ...pending.value.map(invitation => invitation.invitee.id),
]);
const candidates = computed(() => {
  const term = search.value.trim().toLowerCase();
  return agents.value.filter(
    agent =>
      !unavailableIds.value.includes(agent.id) &&
      (!term || agent.name.toLowerCase().includes(term))
  );
});

const toggle = agentId => {
  selectedIds.value = selectedIds.value.includes(agentId)
    ? selectedIds.value.filter(id => id !== agentId)
    : [...selectedIds.value, agentId];
};

const loadState = async () => {
  await store.dispatch('conversationWatchers/show', {
    conversationId: props.conversation.id,
  });
  participants.value =
    store.getters['conversationWatchers/getByConversationId'](
      props.conversation.id
    ) || [];
  const { data } = await ColleagueInvitationsAPI.pending(props.conversation.id);
  pending.value = data.payload;
};

const openDialog = async () => {
  search.value = '';
  selectedIds.value = [];
  dialogRef.value.open();
  store.dispatch('agents/get');
  await loadState();
};

const invite = async () => {
  if (!selectedIds.value.length) return;
  isSaving.value = true;
  try {
    const { data } = await ColleagueInvitationsAPI.invite(
      props.conversation.id,
      selectedIds.value
    );
    pending.value = data.payload;
    selectedIds.value = [];
    useAlert(t('ADD_COLLEAGUE.SENT', { minutes: minutes.value }));
    // Sent: nothing left to do here; reopening shows the invitations still waiting
    dialogRef.value?.close();
  } catch (error) {
    useAlert(t('ADD_COLLEAGUE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const cancelInvitation = async invitation => {
  busyId.value = `invite-${invitation.id}`;
  try {
    await ColleagueInvitationsAPI.cancel(props.conversation.id, invitation.id);
    pending.value = pending.value.filter(item => item.id !== invitation.id);
  } catch (error) {
    useAlert(t('ADD_COLLEAGUE.ERROR'));
  } finally {
    busyId.value = null;
  }
};

const removeParticipant = async participant => {
  busyId.value = `participant-${participant.id}`;
  try {
    await store.dispatch('conversationWatchers/update', {
      conversationId: props.conversation.id,
      userIds: participants.value
        .filter(item => item.id !== participant.id)
        .map(item => item.id),
    });
    participants.value = participants.value.filter(
      item => item.id !== participant.id
    );
  } catch (error) {
    useAlert(t('ADD_COLLEAGUE.ERROR'));
  } finally {
    busyId.value = null;
  }
};

const minutesLeft = invitation =>
  Math.max(0, Math.ceil((invitation.expires_at * 1000 - Date.now()) / 60000));

// An answer arriving while the dialog is open updates its lists
const onInvitation = invitation => {
  if (invitation.conversation_id !== props.conversation.id) return;
  if (!dialogRef.value) return;
  loadState().catch(() => {});
};

const onTool = ({ tool }) => {
  if (tool === CONVERSATION_TOOLS.COLLEAGUES) openDialog();
};
onMounted(() => {
  emitter.on(CONVERSATION_TOOL_EVENT, onTool);
  emitter.on(BUS_EVENTS.COLLEAGUE_INVITATION, onInvitation);
});
onUnmounted(() => {
  emitter.off(CONVERSATION_TOOL_EVENT, onTool);
  emitter.off(BUS_EVENTS.COLLEAGUE_INVITATION, onInvitation);
});
</script>

<template>
  <div class="flex items-center">
    <Dialog
      ref="dialogRef"
      :title="$t('ADD_COLLEAGUE.TITLE')"
      :description="$t('ADD_COLLEAGUE.DESCRIPTION', { minutes })"
      :confirm-button-label="$t('ADD_COLLEAGUE.CONFIRM')"
      :disable-confirm-button="!selectedIds.length"
      :is-loading="isSaving"
      width="md"
      @confirm="invite"
    >
      <div class="flex flex-col gap-4">
        <section v-if="pending.length" class="flex flex-col gap-1">
          <h4 class="text-label-small font-medium text-n-slate-11">
            {{ $t('ADD_COLLEAGUE.PENDING') }}
          </h4>
          <div
            v-for="invitation in pending"
            :key="invitation.id"
            class="flex items-center justify-between gap-2 px-3 py-1.5 rounded-lg bg-n-amber-9/10"
          >
            <span class="text-body-main text-n-slate-12 truncate">
              {{ invitation.invitee.name }}
              <span class="text-label-small text-n-amber-11">
                ·
                {{
                  $t('ADD_COLLEAGUE.EXPIRES_IN', {
                    minutes: minutesLeft(invitation),
                  })
                }}
              </span>
            </span>
            <Button
              :label="$t('ADD_COLLEAGUE.CANCEL_INVITE')"
              :is-loading="busyId === `invite-${invitation.id}`"
              slate
              ghost
              xs
              @click="cancelInvitation(invitation)"
            />
          </div>
        </section>

        <section v-if="participants.length" class="flex flex-col gap-1">
          <h4 class="text-label-small font-medium text-n-slate-11">
            {{ $t('ADD_COLLEAGUE.IN_CONVERSATION') }}
          </h4>
          <div
            v-for="participant in participants"
            :key="participant.id"
            class="flex items-center justify-between gap-2 px-3 py-1.5 rounded-lg bg-n-alpha-1"
          >
            <span class="text-body-main text-n-slate-12 truncate">
              {{ participant.name }}
            </span>
            <Button
              :label="$t('ADD_COLLEAGUE.REMOVE')"
              :is-loading="busyId === `participant-${participant.id}`"
              slate
              ghost
              xs
              @click="removeParticipant(participant)"
            />
          </div>
        </section>

        <section class="flex flex-col gap-2">
          <h4 class="text-label-small font-medium text-n-slate-11">
            {{ $t('ADD_COLLEAGUE.INVITE') }}
          </h4>
          <input
            v-model="search"
            type="search"
            class="!mb-0"
            :placeholder="$t('ADD_COLLEAGUE.SEARCH')"
          />
          <ul class="flex flex-col m-0 p-0 list-none max-h-60 overflow-y-auto">
            <li v-for="agent in candidates" :key="agent.id">
              <button
                type="button"
                class="flex items-center justify-between w-full px-3 py-2 rounded-lg text-start text-body-main"
                :class="
                  selectedIds.includes(agent.id)
                    ? 'bg-n-blue-2 text-n-blue-11'
                    : 'text-n-slate-12 hover:bg-n-alpha-1'
                "
                @click="toggle(agent.id)"
              >
                <span class="truncate">{{ agent.name }}</span>
                <span
                  class="size-4 flex-shrink-0"
                  :class="
                    selectedIds.includes(agent.id)
                      ? 'i-lucide-circle-check'
                      : 'i-lucide-circle-plus'
                  "
                />
              </button>
            </li>
          </ul>
        </section>
      </div>
    </Dialog>
  </div>
</template>
