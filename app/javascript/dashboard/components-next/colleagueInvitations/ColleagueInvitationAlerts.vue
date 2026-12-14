<script setup>
import { onMounted, onUnmounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useIntervalFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import ColleagueInvitationsAPI from 'dashboard/api/colleagueInvitations';
import Button from 'dashboard/components-next/button/Button.vue';

// "Convidar colega": the invitations this agent received, in the corner with a sound, to
// accept (opening the conversation) or decline before the time runs out; the agent who
// invited is told how it ended.
const ALERT_SOUND = '/audio/dashboard/bell.mp3';
const CLOCK_TICK_MS = 15000;
const PENDING = 'pending';

const { t } = useI18n();
const router = useRouter();
const currentUserId = useMapGetter('getCurrentUserID');
const currentUser = useMapGetter('getCurrentUser');

const invitations = ref([]);
const now = ref(Date.now());
const busyId = ref(null);

const playSound = () => {
  const volume = currentUser.value?.ui_settings?.notification_volume ?? 100;
  const audio = new Audio(ALERT_SOUND);
  audio.volume = volume / 100;
  audio.play().catch(() => {});
};

const minutesLeft = invitation =>
  Math.max(0, Math.ceil((invitation.expires_at * 1000 - now.value) / 60000));

const remove = id => {
  invitations.value = invitations.value.filter(item => item.id !== id);
};

const loadMine = async () => {
  const { data } = await ColleagueInvitationsAPI.mine();
  invitations.value = data.payload;
};

// How an invitation this agent sent ended, as a short notice
const OUTCOME_MESSAGES = {
  accepted: 'COLLEAGUE_INVITATIONS.OUTCOME.ACCEPTED',
  declined: 'COLLEAGUE_INVITATIONS.OUTCOME.DECLINED',
  expired: 'COLLEAGUE_INVITATIONS.OUTCOME.EXPIRED',
};

const onInvitation = invitation => {
  const isMine = invitation.invitee.id === currentUserId.value;
  if (isMine && invitation.status === PENDING) {
    remove(invitation.id);
    invitations.value = [...invitations.value, invitation];
    playSound();
    return;
  }
  if (isMine) remove(invitation.id);

  const message = OUTCOME_MESSAGES[invitation.status];
  if (invitation.inviter.id === currentUserId.value && message) {
    useAlert(t(message, { name: invitation.invitee.name }));
  }
};

const accept = async invitation => {
  busyId.value = invitation.id;
  try {
    await ColleagueInvitationsAPI.accept(invitation.id);
    remove(invitation.id);
    router.push({
      name: 'inbox_conversation',
      params: { conversation_id: invitation.conversation_id },
    });
  } catch (error) {
    remove(invitation.id);
    useAlert(t('COLLEAGUE_INVITATIONS.GONE'));
  } finally {
    busyId.value = null;
  }
};

const decline = async invitation => {
  busyId.value = invitation.id;
  try {
    await ColleagueInvitationsAPI.decline(invitation.id);
  } catch (error) {
    // Already answered, cancelled or expired: nothing left to decline
  } finally {
    remove(invitation.id);
    busyId.value = null;
  }
};

useIntervalFn(() => {
  now.value = Date.now();
  invitations.value = invitations.value.filter(item => minutesLeft(item) > 0);
}, CLOCK_TICK_MS);

watch(
  currentUserId,
  userId => {
    if (userId) loadMine().catch(() => {});
  },
  { immediate: true }
);
onMounted(() => emitter.on(BUS_EVENTS.COLLEAGUE_INVITATION, onInvitation));
onUnmounted(() => emitter.off(BUS_EVENTS.COLLEAGUE_INVITATION, onInvitation));
</script>

<template>
  <div
    v-if="invitations.length"
    class="fixed z-50 flex flex-col gap-2 end-4 top-16 w-80 max-w-[calc(100vw-2rem)]"
  >
    <div
      v-for="invitation in invitations.slice(0, 3)"
      :key="invitation.id"
      class="flex flex-col gap-2 p-3 rounded-xl shadow-lg bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-brand/40"
    >
      <div class="flex items-start gap-2">
        <span
          class="i-lucide-user-plus size-4 flex-shrink-0 mt-0.5 text-n-brand"
        />
        <div class="flex flex-col min-w-0 flex-1">
          <span class="text-label-small font-medium text-n-brand">
            {{ $t('COLLEAGUE_INVITATIONS.ALERT_TITLE') }}
          </span>
          <span class="text-body-main text-n-slate-12">
            {{
              $t('COLLEAGUE_INVITATIONS.ALERT_TEXT', {
                inviter: invitation.inviter.name,
                contact:
                  invitation.contact_name || `#${invitation.conversation_id}`,
              })
            }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{
              $t('COLLEAGUE_INVITATIONS.EXPIRES_IN', {
                minutes: minutesLeft(invitation),
              })
            }}
          </span>
        </div>
      </div>
      <div class="flex flex-wrap gap-1.5">
        <Button
          :label="$t('COLLEAGUE_INVITATIONS.ACCEPT')"
          :is-loading="busyId === invitation.id"
          icon="i-lucide-check"
          size="xs"
          @click="accept(invitation)"
        />
        <Button
          :label="$t('COLLEAGUE_INVITATIONS.DECLINE')"
          :disabled="busyId === invitation.id"
          size="xs"
          slate
          faded
          @click="decline(invitation)"
        />
      </div>
    </div>
  </div>
</template>
