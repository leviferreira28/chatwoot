<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useRoute } from 'vue-router';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import ConversationAPI from 'dashboard/api/inbox/conversation';
import MessageAPI from 'dashboard/api/inbox/message';
import Button from 'dashboard/components-next/button/Button.vue';

// Live, read-only view of one conversation for a supervisor. Private notes are always
// allowed; replying to the customer needs the supervisor to take the conversation over.
const props = defineProps({
  conversation: {
    type: Object,
    required: true,
  },
  inboxName: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['assigned', 'close', 'transfer']);

const MESSAGES_REFRESH_MS = 3000;
const TIME_FORMAT = 'dd/MM HH:mm';
const MESSAGE_TYPES = { INCOMING: 0, OUTGOING: 1, ACTIVITY: 2 };

const { t } = useI18n();
const route = useRoute();
const currentUserId = useMapGetter('getCurrentUserID');

const messages = ref([]);
const listRef = ref(null);
const draft = ref('');
const isPrivate = ref(true);
const isSending = ref(false);
const isAssigning = ref(false);

const assignee = computed(() => props.conversation.meta?.assignee);
const isMine = computed(() => assignee.value?.id === currentUserId.value);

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
  const response = await ConversationAPI.getPreviousMessages({
    conversationId: props.conversation.id,
  });
  const latest = response.data.payload;
  const changed =
    latest.length !== messages.value.length ||
    latest[latest.length - 1]?.id !==
      messages.value[messages.value.length - 1]?.id;
  messages.value = latest;
  if (changed) scrollToBottom();
};

const takeOver = async () => {
  isAssigning.value = true;
  try {
    await ConversationAPI.assignAgent({
      conversationId: props.conversation.id,
      agentId: currentUserId.value,
    });
    isPrivate.value = false;
    emit('assigned');
    useAlert(t('SUPERVISION.ASSIGNED'));
  } catch (error) {
    useAlert(t('SUPERVISION.ASSIGN_ERROR'));
  } finally {
    isAssigning.value = false;
  }
};

const send = async () => {
  const message = draft.value.trim();
  if (!message) return;
  isSending.value = true;
  try {
    await MessageAPI.create({
      conversationId: props.conversation.id,
      message,
      private: isPrivate.value || !isMine.value,
    });
    draft.value = '';
    await loadMessages();
  } catch (error) {
    useAlert(t('SUPERVISION.SEND_ERROR'));
  } finally {
    isSending.value = false;
  }
};

watch(
  () => props.conversation.id,
  () => {
    messages.value = [];
    draft.value = '';
    isPrivate.value = true;
    loadMessages().catch(() => {});
  },
  { immediate: true }
);

watch(isMine, mine => {
  if (!mine) isPrivate.value = true;
});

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
          {{ conversation.meta?.sender?.name }}
          <span class="text-n-slate-10">#{{ conversation.id }}</span>
        </h2>
        <span class="text-label-small text-n-slate-11 truncate">
          {{ inboxName }}
          <template v-if="conversation.meta?.team">
            · {{ conversation.meta.team.name }}
          </template>
          ·
          {{
            assignee
              ? $t('SUPERVISION.ASSIGNED_TO', {
                  name: assignee.available_name || assignee.name,
                })
              : $t('SUPERVISION.UNASSIGNED')
          }}
        </span>
      </div>
      <div class="flex items-center gap-2">
        <Button
          v-if="!isMine"
          :label="$t('SUPERVISION.TAKE_OVER')"
          :is-loading="isAssigning"
          icon="i-lucide-user-check"
          sm
          @click="takeOver"
        />
        <Button
          :label="$t('SUPERVISION.AGENTS.TRANSFER')"
          icon="i-lucide-arrow-right-left"
          slate
          faded
          sm
          @click="emit('transfer', conversation)"
        />
        <router-link :to="conversationRoute">
          <Button
            v-tooltip.top="$t('SUPERVISION.OPEN_CONVERSATION')"
            icon="i-lucide-external-link"
            slate
            faded
            sm
          />
        </router-link>
        <Button icon="i-lucide-x" slate ghost sm @click="emit('close')" />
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
            {{ message.sender?.available_name || message.sender?.name }}
            · {{ formatTime(message.created_at) }}
            <template v-if="message.private">
              · {{ $t('SUPERVISION.PRIVATE_NOTE') }}
            </template>
          </span>
          <p
            v-if="message.content"
            class="text-body-main text-n-slate-12 whitespace-pre-wrap break-words"
          >
            {{ message.content }}
          </p>
          <a
            v-for="attachment in message.attachments || []"
            :key="attachment.id"
            :href="attachment.data_url"
            target="_blank"
            rel="noopener noreferrer"
            class="text-label-small text-n-blue-11 hover:underline"
          >
            {{ $t('SUPERVISION.ATTACHMENT', { type: attachment.file_type }) }}
          </a>
        </div>
      </template>
    </div>

    <footer class="flex flex-col gap-2 p-3 border-t border-n-weak">
      <div class="flex gap-2">
        <Button
          :label="$t('SUPERVISION.MODE_PRIVATE')"
          :faded="!isPrivate"
          :slate="!isPrivate"
          xs
          @click="isPrivate = true"
        />
        <Button
          v-tooltip.top="
            isMine ? null : $t('SUPERVISION.REPLY_NEEDS_TAKE_OVER')
          "
          :label="$t('SUPERVISION.MODE_REPLY')"
          :disabled="!isMine"
          :faded="isPrivate"
          :slate="isPrivate"
          xs
          @click="isPrivate = false"
        />
      </div>
      <div class="flex items-end gap-2">
        <textarea
          v-model="draft"
          rows="2"
          class="!mb-0 flex-1 resize-none"
          :class="{ '!bg-n-amber-9/10': isPrivate }"
          :placeholder="
            isPrivate
              ? $t('SUPERVISION.PRIVATE_PLACEHOLDER')
              : $t('SUPERVISION.REPLY_PLACEHOLDER')
          "
          @keydown.enter.exact.prevent="send"
        />
        <Button
          icon="i-lucide-send"
          :is-loading="isSending"
          :disabled="!draft.trim()"
          @click="send"
        />
      </div>
    </footer>
  </section>
</template>
