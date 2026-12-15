<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import ColleagueInvitationsAPI from 'dashboard/api/colleagueInvitations';
import { useColleagueInvitations } from 'dashboard/composables/useColleagueInvitations';
import Button from 'dashboard/components-next/button/Button.vue';

// Covers a conversation the agent was invited into and hasn't accepted yet: they see and
// take part in it only after accepting.
const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const { t } = useI18n();
const router = useRouter();
const { pendingFor, remove } = useColleagueInvitations();
const isBusy = ref(false);

const invitation = computed(() => pendingFor(props.conversationId));

const accept = async () => {
  isBusy.value = true;
  try {
    await ColleagueInvitationsAPI.accept(invitation.value.id);
  } catch (error) {
    useAlert(t('COLLEAGUE_INVITATIONS.GONE'));
  } finally {
    remove(invitation.value.id);
    isBusy.value = false;
  }
};

const decline = async () => {
  isBusy.value = true;
  const { id } = invitation.value;
  try {
    await ColleagueInvitationsAPI.decline(id);
  } catch (error) {
    // Already answered, cancelled or expired: nothing left to decline
  } finally {
    remove(id);
    isBusy.value = false;
    router.push({ name: 'home' });
  }
};
</script>

<template>
  <div
    v-if="invitation"
    class="absolute inset-0 z-20 flex items-center justify-center p-6 bg-n-surface-1"
  >
    <div class="flex flex-col items-center gap-3 max-w-sm text-center">
      <span class="i-lucide-user-plus size-8 text-n-brand" />
      <span class="text-heading-3 text-n-slate-12">
        {{ $t('COLLEAGUE_INVITATIONS.GATE_TITLE') }}
      </span>
      <span class="text-body-main text-n-slate-11">
        {{
          $t('COLLEAGUE_INVITATIONS.GATE_TEXT', {
            inviter: invitation.inviter.name,
          })
        }}
      </span>
      <div class="flex gap-2">
        <Button
          :label="$t('COLLEAGUE_INVITATIONS.ACCEPT')"
          icon="i-lucide-check"
          :is-loading="isBusy"
          @click="accept"
        />
        <Button
          :label="$t('COLLEAGUE_INVITATIONS.DECLINE')"
          :disabled="isBusy"
          slate
          faded
          @click="decline"
        />
      </div>
    </div>
  </div>
</template>
