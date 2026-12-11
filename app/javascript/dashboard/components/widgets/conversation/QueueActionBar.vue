<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { QUEUE_STATES } from 'dashboard/helper/conversationQueue';
import Button from 'dashboard/components-next/button/Button.vue';
import TransferConversationDialog from './TransferConversationDialog.vue';

// Shown instead of the reply box while the conversation waits in the queue or is with the
// bot: the agent reads it, then takes it or forwards it to a colleague or a team
const props = defineProps({
  conversation: { type: Object, required: true },
  state: { type: String, required: true },
});

const { t } = useI18n();
const store = useStore();
const currentUser = useMapGetter('getCurrentUser');

const transferRef = ref(null);
const isBusy = ref(false);

const message = computed(() =>
  props.state === QUEUE_STATES.AUTOMATION
    ? t('CONVERSATION_QUEUE.AUTOMATION')
    : t('CONVERSATION_QUEUE.WAITING')
);

// Out of the bot, the conversation goes back to open for the agent
const openForAgents = async () => {
  if (props.conversation.status === 'open') return;
  await store.dispatch('toggleStatus', {
    conversationId: props.conversation.id,
    status: 'open',
  });
};

const take = async () => {
  isBusy.value = true;
  try {
    await store.dispatch('assignAgent', {
      conversationId: props.conversation.id,
      agentId: currentUser.value.id,
    });
    await openForAgents();
    useAlert(t('CONVERSATION_QUEUE.TAKEN'));
  } catch (error) {
    useAlert(t('CONVERSATION_QUEUE.ERROR'));
  } finally {
    isBusy.value = false;
  }
};

const openForward = () => transferRef.value.open();
</script>

<template>
  <div
    class="flex flex-wrap items-center justify-between gap-3 mx-2 my-2 px-4 py-3 rounded-xl bg-n-solid-2 outline outline-1 outline-n-weak"
  >
    <div class="flex items-center gap-2 min-w-0">
      <span
        class="size-4 flex-shrink-0 text-n-amber-11"
        :class="
          state === QUEUE_STATES.AUTOMATION ? 'i-lucide-bot' : 'i-lucide-clock'
        "
      />
      <span class="text-sm text-n-slate-12">{{ message }}</span>
    </div>
    <div class="flex items-center gap-2">
      <Button
        :label="$t('CONVERSATION_QUEUE.FORWARD')"
        icon="i-lucide-forward"
        slate
        faded
        sm
        :disabled="isBusy"
        @click="openForward"
      />
      <Button
        :label="$t('CONVERSATION_QUEUE.TAKE')"
        icon="i-lucide-hand"
        sm
        :is-loading="isBusy"
        @click="take"
      />
    </div>

    <TransferConversationDialog
      ref="transferRef"
      :conversation="conversation"
      reopen
    />
  </div>
</template>
