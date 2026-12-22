<script setup>
import { useKzPermissions } from 'dashboard/composables/useKzPermissions';
import { computed, ref } from 'vue';
import { useIntervalFn } from '@vueuse/core';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { useReturnToQueue } from 'dashboard/composables/useReturnToQueue';
import { useStandardGreeting } from 'dashboard/composables/useStandardGreeting';
import {
  QUEUE_STATES,
  acceptCountdown,
  formatCountdown,
} from 'dashboard/helper/conversationQueue';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Button from 'dashboard/components-next/button/Button.vue';
import TransferConversationDialog from './TransferConversationDialog.vue';

// Shown instead of the reply box while the conversation waits in the queue, is with the
// bot, or waits for the agent it reached by distribution or transfer to start it. In the
// queue the agent takes it or forwards it; the agent it reached starts it ("Iniciar
// atendimento", which sends the standard greeting) or returns it with a reason ("Devolver").
const props = defineProps({
  conversation: { type: Object, required: true },
  state: { type: String, required: true },
});

const emit = defineEmits(['accepted', 'taken']);

const { t } = useI18n();
const store = useStore();
const currentUser = useMapGetter('getCurrentUser');
const { requestReturn } = useReturnToQueue();
const { can } = useKzPermissions();
const {
  template: greetingTemplate,
  onTake: greetingOnTake,
  greetingText,
} = useStandardGreeting(() => props.conversation);

const COUNTDOWN_TICK_MS = 1000;

const transferRef = ref(null);
const isBusy = ref(false);
const nowSeconds = ref(Math.floor(Date.now() / 1000));

useIntervalFn(() => {
  nowSeconds.value = Math.floor(Date.now() / 1000);
}, COUNTDOWN_TICK_MS);

const isAwaitingAccept = computed(
  () => props.state === QUEUE_STATES.AWAITING_ACCEPT
);

// "Tempo restante para iniciar", red in the last 30%, when the inbox has a time limit
const countdown = computed(() =>
  isAwaitingAccept.value
    ? acceptCountdown(props.conversation, nowSeconds.value)
    : null
);

const isMine = computed(
  () => props.conversation.meta?.assignee?.id === currentUser.value?.id
);

const message = computed(() => {
  if (props.state === QUEUE_STATES.AUTOMATION) {
    return t('CONVERSATION_QUEUE.AUTOMATION');
  }
  if (!isAwaitingAccept.value) return t('CONVERSATION_QUEUE.WAITING');
  if (isMine.value) return t('CONVERSATION_QUEUE.AWAITING_ACCEPT');
  return t('CONVERSATION_QUEUE.AWAITING_ACCEPT_OTHER', {
    agent: props.conversation.meta?.assignee?.name,
  });
});

const icon = computed(() => {
  if (props.state === QUEUE_STATES.AUTOMATION) return 'i-lucide-bot';
  if (isAwaitingAccept.value) return 'i-lucide-hourglass';
  return 'i-lucide-clock';
});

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
    // "Mensagens padrão" may leave the greeting in the reply box for the agent to send
    if (greetingOnTake.value && greetingTemplate.value) {
      emit('taken', greetingText());
    }
  } catch (error) {
    useAlert(t('CONVERSATION_QUEUE.ERROR'));
  } finally {
    isBusy.value = false;
  }
};

// The server sends the greeting in the same step; out of the WhatsApp window it could not,
// so it waits in the reply box for the agent
const accept = async () => {
  isBusy.value = true;
  try {
    const { data } = await ConversationToolsAPI.accept(props.conversation.id);
    await store.dispatch('updateConversation', {
      ...props.conversation,
      additional_attributes: data.additional_attributes,
      updated_at: data.updated_at,
    });
    const waitsInEditor =
      data.greeting === 'window_closed' && greetingTemplate.value;
    emit('accepted', waitsInEditor ? greetingText() : '');
  } catch (error) {
    useAlert(error?.response?.data?.error || t('CONVERSATION_QUEUE.ERROR'));
  } finally {
    isBusy.value = false;
  }
};

const giveBack = () => requestReturn(props.conversation);

const openForward = () => transferRef.value.open();
</script>

<template>
  <div
    class="flex flex-wrap items-center justify-between gap-3 mx-2 my-2 px-4 py-3 rounded-xl bg-n-solid-2 outline outline-1 outline-n-weak"
  >
    <div class="flex items-center gap-2 min-w-0">
      <span class="size-4 flex-shrink-0 text-n-amber-11" :class="icon" />
      <span class="text-sm text-n-slate-12">{{ message }}</span>
      <span
        v-if="countdown"
        class="flex-shrink-0 px-2 py-0.5 rounded-md text-label-small font-medium tabular-nums"
        :class="
          countdown.urgent
            ? 'bg-n-ruby-3 text-n-ruby-11'
            : 'bg-n-alpha-2 text-n-slate-11'
        "
      >
        {{
          $t('CONVERSATION_QUEUE.TIME_LEFT', {
            time: formatCountdown(countdown.remaining),
          })
        }}
      </span>
    </div>
    <div v-if="isAwaitingAccept && isMine" class="flex items-center gap-2">
      <Button
        v-if="can('return_to_queue')"
        :label="$t('CONVERSATION_QUEUE.GIVE_BACK')"
        icon="i-lucide-undo-2"
        slate
        faded
        sm
        :disabled="isBusy"
        @click="giveBack"
      />
      <Button
        :label="$t('CONVERSATION_QUEUE.ACCEPT')"
        icon="i-lucide-play"
        sm
        :is-loading="isBusy"
        @click="accept"
      />
    </div>
    <div v-else class="flex items-center gap-2">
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
        v-if="!isAwaitingAccept"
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
