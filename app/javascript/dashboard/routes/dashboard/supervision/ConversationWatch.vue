<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useRoute } from 'vue-router';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import LiveMonitorAPI from 'dashboard/api/liveMonitor';
import { useMessageFormatter } from 'shared/composables/useMessageFormatter';
import Button from 'dashboard/components-next/button/Button.vue';

// Read-only view of one conversation for the supervisor, refreshed every few seconds,
// with the moves: take it over, transfer it, return it to the queue or open it.
const props = defineProps({
  conversation: {
    type: Object,
    required: true,
  },
  inboxName: {
    type: String,
    default: '',
  },
  teamName: {
    type: String,
    default: '',
  },
  assigneeName: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['changed', 'close', 'transfer']);

const MESSAGES_REFRESH_MS = 4000;
const TIME_FORMAT = 'dd/MM HH:mm';
const MESSAGE_TYPES = { INCOMING: 0, OUTGOING: 1, ACTIVITY: 2 };

// Messages as the agents see them: **bold** and _italic_ formatted, not as marks
const { formatMessage } = useMessageFormatter();
const { t } = useI18n();
const route = useRoute();
const currentUserId = useMapGetter('getCurrentUserID');

const messages = ref([]);
const listRef = ref(null);
const busyAction = ref('');

const isMine = computed(
  () => props.conversation.assignee_id === currentUserId.value
);

const conversationRoute = computed(() => ({
  name: 'inbox_conversation',
  params: {
    accountId: route.params.accountId,
    conversation_id: props.conversation.id,
  },
}));

const formatTime = timestamp => format(fromUnixTime(timestamp), TIME_FORMAT);

const bubbleClass = message => {
  if (message.private) return 'bg-n-amber-9/10 self-end';
  if (message.message_type === MESSAGE_TYPES.INCOMING) {
    return 'bg-n-alpha-2 self-start';
  }
  return 'bg-n-brand/10 self-end';
};

const scrollToBottom = async () => {
  await nextTick();
  if (listRef.value) listRef.value.scrollTop = listRef.value.scrollHeight;
};

const loadMessages = async () => {
  const response = await LiveMonitorAPI.messages(props.conversation.id);
  const latest = response.data.payload;
  const changed =
    latest.length !== messages.value.length ||
    latest[latest.length - 1]?.id !==
      messages.value[messages.value.length - 1]?.id;
  messages.value = latest;
  if (changed) scrollToBottom();
};

const runMove = async (key, payload, successMessage) => {
  busyAction.value = key;
  try {
    await LiveMonitorAPI.transfer({
      conversationIds: [props.conversation.id],
      ...payload,
    });
    useAlert(successMessage);
    emit('changed');
  } catch (error) {
    useAlert(t('SUPERVISION.WATCH.ERROR'));
  } finally {
    busyAction.value = '';
  }
};

const takeOver = () =>
  runMove(
    'take',
    { target: 'agent', agentId: currentUserId.value },
    t('SUPERVISION.WATCH.TAKEN')
  );

const returnToQueue = () =>
  runMove('return', { target: 'queue' }, t('SUPERVISION.WATCH.RETURNED'));

watch(
  () => props.conversation.id,
  () => {
    messages.value = [];
    loadMessages().catch(() => useAlert(t('SUPERVISION.WATCH.LOAD_ERROR')));
  },
  { immediate: true }
);

useIntervalFn(() => {
  loadMessages().catch(() => {});
}, MESSAGES_REFRESH_MS);
</script>

<template>
  <section class="flex flex-col flex-1 min-w-0 min-h-0 border-s border-n-weak">
    <header
      class="flex flex-wrap items-center justify-between gap-2 px-4 py-3 border-b border-n-weak"
    >
      <div class="flex flex-col min-w-0">
        <h2 class="text-heading-3 text-n-slate-12 truncate">
          {{ conversation.contact_name }}
          <span class="text-n-slate-10">#{{ conversation.id }}</span>
        </h2>
        <span class="text-label-small text-n-slate-11 truncate">
          {{ inboxName }}
          <template v-if="teamName"> · {{ teamName }} </template>
          ·
          {{
            assigneeName
              ? $t('SUPERVISION.WATCH.WITH', { name: assigneeName })
              : $t('SUPERVISION.CONVERSATIONS.UNASSIGNED')
          }}
        </span>
      </div>
      <div class="flex flex-wrap items-center gap-2">
        <Button
          v-if="!isMine"
          :label="$t('SUPERVISION.WATCH.TAKE_OVER')"
          :is-loading="busyAction === 'take'"
          icon="i-lucide-user-check"
          sm
          @click="takeOver"
        />
        <Button
          :label="$t('SUPERVISION.WATCH.TRANSFER')"
          icon="i-lucide-arrow-right-left"
          slate
          faded
          sm
          @click="emit('transfer', conversation)"
        />
        <Button
          v-if="conversation.assignee_id"
          :label="$t('SUPERVISION.WATCH.RETURN')"
          :is-loading="busyAction === 'return'"
          icon="i-lucide-undo-2"
          slate
          faded
          sm
          @click="returnToQueue"
        />
        <router-link :to="conversationRoute">
          <Button
            v-tooltip.top="$t('SUPERVISION.WATCH.OPEN')"
            icon="i-lucide-external-link"
            slate
            faded
            sm
          />
        </router-link>
        <Button
          v-tooltip.top="$t('SUPERVISION.WATCH.CLOSE')"
          icon="i-lucide-x"
          slate
          ghost
          sm
          @click="emit('close')"
        />
      </div>
    </header>

    <div
      ref="listRef"
      class="flex flex-col flex-1 gap-2 p-4 overflow-y-auto min-h-0"
    >
      <template v-for="message in messages" :key="message.id">
        <p
          v-if="message.message_type === MESSAGE_TYPES.ACTIVITY"
          class="self-center text-label-small text-n-slate-10 text-center"
        >
          {{ message.content }}
        </p>
        <div
          v-else
          class="flex flex-col gap-1 max-w-[80%] px-3 py-2 rounded-xl"
          :class="bubbleClass(message)"
        >
          <span class="text-label-small text-n-slate-11">
            {{ message.sender_name }}
            · {{ formatTime(message.created_at) }}
            <template v-if="message.private">
              · {{ $t('SUPERVISION.WATCH.PRIVATE_NOTE') }}
            </template>
          </span>
          <div
            v-if="message.content"
            v-dompurify-html="
              formatMessage(message.content, false, message.private)
            "
            class="text-body-main text-n-slate-12 break-words [&_p]:mb-0"
          />
          <a
            v-for="attachment in message.attachments"
            :key="attachment.id"
            :href="attachment.data_url"
            target="_blank"
            rel="noopener noreferrer"
            class="text-label-small text-n-blue-11 hover:underline"
          >
            {{
              $t('SUPERVISION.WATCH.ATTACHMENT', { type: attachment.file_type })
            }}
          </a>
        </div>
      </template>
    </div>

    <p
      class="mb-0 px-4 py-2 border-t border-n-weak text-label-small text-n-slate-11"
    >
      {{ $t('SUPERVISION.WATCH.READ_ONLY') }}
    </p>
  </section>
</template>
