<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import { useAlert } from 'dashboard/composables';
import MessageAPI from 'dashboard/api/inbox/message';
import TasksAPI from 'dashboard/api/captain/tasks';
import { useMessageFormatter } from 'shared/composables/useMessageFormatter';
import { quickReadConversation } from 'dashboard/composables/useQuickRead';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "Leitura rápida": a conversation read without entering it, from the list or the contact's
// history. Only reads: it doesn't mark it as read, assign it or change anything. A short AI
// summary on a click, for a quick look before reading.
const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const { formatMessage } = useMessageFormatter();

const TIME_FORMAT = 'dd/MM HH:mm';
const MESSAGE_TYPES = { INCOMING: 0, OUTGOING: 1, ACTIVITY: 2 };
// The messages endpoint answers 20 at a time
const PAGE_SIZE = 20;

const dialogRef = ref(null);
const listRef = ref(null);
const messages = ref([]);
const hasOlder = ref(false);
const isLoading = ref(false);
const summary = ref('');
const isSummarizing = ref(false);

const conversationId = computed(() => quickReadConversation.value?.id);
const title = computed(() =>
  t('QUICK_READ.TITLE', {
    id: conversationId.value,
    name: quickReadConversation.value?.title || '',
  })
);

const formatTime = timestamp => format(fromUnixTime(timestamp), TIME_FORMAT);

const speaker = message => {
  if (message.private) return t('QUICK_READ.NOTE');
  if (message.message_type === MESSAGE_TYPES.INCOMING) {
    return message.sender?.name || t('QUICK_READ.CUSTOMER');
  }
  return (
    message.content_attributes?.ai_agent?.name ||
    message.sender?.available_name ||
    message.sender?.name ||
    t('QUICK_READ.SYSTEM')
  );
};

const bubbleClass = message => {
  if (message.private) return 'bg-n-amber-9/10 self-end';
  if (message.message_type === MESSAGE_TYPES.INCOMING) {
    return 'bg-n-alpha-2 self-start';
  }
  return 'bg-n-brand/10 self-end';
};

const attachmentsLabel = message =>
  (message.attachments || [])
    .map(file => t(`QUICK_READ.FILE.${file.file_type}`, file.file_type))
    .join(', ');

const load = async before => {
  isLoading.value = true;
  try {
    const { data } = await MessageAPI.getPreviousMessages({
      conversationId: conversationId.value,
      before,
    });
    const page = data.payload || [];
    hasOlder.value = page.length >= PAGE_SIZE;
    messages.value = before ? [...page, ...messages.value] : page;
    if (!before) {
      await nextTick();
      if (listRef.value) listRef.value.scrollTop = listRef.value.scrollHeight;
    }
  } catch (error) {
    useAlert(t('QUICK_READ.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const loadOlder = () => load(messages.value[0]?.id);

const summarize = async () => {
  isSummarizing.value = true;
  try {
    const { data } = await TasksAPI.summarize(conversationId.value);
    summary.value = (data.message || '').replace(/\*\*/g, '').trim();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('QUICK_READ.SUMMARY_ERROR'));
  } finally {
    isSummarizing.value = false;
  }
};

const openConversation = () => {
  router.push({
    name: 'inbox_conversation',
    params: {
      accountId: route.params.accountId,
      conversation_id: conversationId.value,
    },
  });
  dialogRef.value?.close();
};

watch(quickReadConversation, value => {
  if (!value) return;
  messages.value = [];
  summary.value = '';
  dialogRef.value?.open();
  load();
});
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="title"
    :show-confirm-button="false"
    :cancel-button-label="$t('QUICK_READ.CLOSE')"
    width="2xl"
    overflow-y-auto
  >
    <div class="flex flex-col gap-3">
      <div class="flex items-center justify-between gap-2">
        <Button
          type="button"
          :label="$t('QUICK_READ.SUMMARY')"
          icon="i-lucide-sparkles"
          link
          xs
          :is-loading="isSummarizing"
          @click="summarize"
        />
        <Button
          type="button"
          :label="$t('QUICK_READ.OPEN')"
          icon="i-lucide-external-link"
          xs
          @click="openConversation"
        />
      </div>
      <p
        v-if="summary"
        class="mb-0 px-3 py-2 rounded-lg bg-n-alpha-2 text-body-main text-n-slate-12 whitespace-pre-line"
      >
        {{ summary }}
      </p>
      <div
        ref="listRef"
        class="flex flex-col gap-2 max-h-[55vh] overflow-y-auto pe-1"
      >
        <Button
          v-if="hasOlder && messages.length"
          type="button"
          :label="$t('QUICK_READ.OLDER')"
          slate
          faded
          xs
          class="self-center"
          :is-loading="isLoading"
          @click="loadOlder"
        />
        <template v-for="message in messages" :key="message.id">
          <p
            v-if="message.message_type === MESSAGE_TYPES.ACTIVITY"
            class="mb-0 self-center text-label-small text-n-slate-10"
          >
            {{
              $t('QUICK_READ.LINE', {
                who: message.content,
                time: formatTime(message.created_at),
              })
            }}
          </p>
          <div
            v-else
            class="flex flex-col gap-0.5 max-w-[85%] px-3 py-2 rounded-xl"
            :class="bubbleClass(message)"
          >
            <span class="text-label-small text-n-slate-11">
              {{
                $t('QUICK_READ.LINE', {
                  who: speaker(message),
                  time: formatTime(message.created_at),
                })
              }}
            </span>
            <span
              v-if="message.content"
              v-dompurify-html="
                formatMessage(message.content, false, message.private)
              "
              class="text-body-main text-n-slate-12 break-words"
            />
            <span
              v-if="attachmentsLabel(message)"
              class="text-label-small text-n-slate-11"
            >
              {{
                $t('QUICK_READ.ATTACHMENTS', {
                  files: attachmentsLabel(message),
                })
              }}
            </span>
          </div>
        </template>
        <p
          v-if="!isLoading && !messages.length"
          class="mb-0 text-label-small text-n-slate-11"
        >
          {{ $t('QUICK_READ.EMPTY') }}
        </p>
      </div>
    </div>
  </Dialog>
</template>
