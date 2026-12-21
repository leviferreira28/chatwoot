<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import AssistantAPI from 'dashboard/api/assistant';
import { useMessageFormatter } from 'shared/composables/useMessageFormatter';
import {
  assistantProfile,
  assistantSession,
  describeArguments,
  queuedQuestion,
} from 'dashboard/composables/useAssistant';
import Button from 'dashboard/components-next/button/Button.vue';
import AssistantMascot from './AssistantMascot.vue';

// The agent's chat with the assistant: questions, answers, and the actions it wants to take,
// which only run after Confirmar. Inside a conversation it knows the conversation and its
// answers can go to the reply box.
const props = defineProps({
  conversationId: { type: [Number, String], default: null },
  isExpanded: { type: Boolean, default: false },
});
const emit = defineEmits(['close', 'toggleExpand']);

// The assistant answers in Markdown (bold, lists, `code`): shown formatted, not with the marks
const { formatMessage } = useMessageFormatter();
const { t } = useI18n();

const assistantName = computed(
  () => assistantProfile.name || t('ASSISTANT.TITLE')
);

const session = computed(() => assistantSession(props.conversationId));
// Answers so far, so the mascot hops on each new one
const answerCount = computed(
  () =>
    session.value.messages.filter(message => message.role === 'assistant')
      .length
);
const draft = ref('');
const listRef = ref(null);
const runningActionId = ref(null);

const suggestions = computed(() =>
  props.conversationId
    ? [
        t('ASSISTANT.SUGGESTIONS.SUMMARY'),
        t('ASSISTANT.SUGGESTIONS.INVOICES'),
        t('ASSISTANT.SUGGESTIONS.REPLY'),
      ]
    : [t('ASSISTANT.SUGGESTIONS.HOW_TO'), t('ASSISTANT.SUGGESTIONS.FIND')]
);

const scrollDown = async () => {
  await nextTick();
  listRef.value?.scrollTo({ top: listRef.value.scrollHeight });
};
watch(() => session.value.messages.length, scrollDown);

const history = () =>
  session.value.messages.map(({ role, content }) => ({ role, content }));

// The server's reason when there is one; otherwise the HTTP status, to tell what failed
const assistantError = error => {
  const data = error?.response?.data;
  const reason = data?.error || data?.message;
  if (reason) return reason;
  const status = error?.response?.status;
  return status
    ? t('ASSISTANT.ERROR_STATUS', { status })
    : t('ASSISTANT.ERROR');
};

const ask = async text => {
  const question = (text ?? draft.value).trim();
  if (!question || session.value.isLoading) return;
  const current = session.value;
  draft.value = '';
  current.pending = [];
  current.messages.push({ role: 'user', content: question });
  current.isLoading = true;
  try {
    const { data } = await AssistantAPI.chat({
      messages: history(),
      conversationId: props.conversationId,
    });
    if (data.reply)
      current.messages.push({ role: 'assistant', content: data.reply });
    current.pending = data.pending_actions || [];
  } catch (error) {
    current.messages.push({
      role: 'assistant',
      content: assistantError(error),
      failed: true,
    });
  } finally {
    current.isLoading = false;
  }
};

const confirm = async action => {
  runningActionId.value = action.id;
  const current = session.value;
  try {
    const { data } = await AssistantAPI.execute({
      tool: action.tool,
      args: action.arguments,
      conversationId: props.conversationId,
    });
    current.messages.push({
      role: 'assistant',
      content: t('ASSISTANT.ACTION_DONE', { result: data.result }),
    });
  } catch (error) {
    current.messages.push({
      role: 'assistant',
      content: t('ASSISTANT.ACTION_FAILED', {
        error: assistantError(error),
      }),
      failed: true,
    });
  } finally {
    current.pending = current.pending.filter(item => item.id !== action.id);
    runningActionId.value = null;
  }
};

const cancel = action => {
  const current = session.value;
  current.pending = current.pending.filter(item => item.id !== action.id);
  current.messages.push({
    role: 'assistant',
    content: t('ASSISTANT.ACTION_CANCELLED'),
  });
};

// A question sent from the ✨ menu of the reply box
watch(
  queuedQuestion,
  question => {
    if (!question || !props.conversationId) return;
    queuedQuestion.value = '';
    ask(question);
  },
  { immediate: true }
);

const useAsReply = text => {
  emitter.emit(BUS_EVENTS.INSERT_INTO_RICH_EDITOR, text);
};

const clear = () => {
  session.value.messages = [];
  session.value.pending = [];
};

const onKeydown = event => {
  if (event.key === 'Enter' && !event.shiftKey) {
    event.preventDefault();
    ask();
  }
};
</script>

<template>
  <div class="flex flex-col w-full h-full min-h-0 bg-n-surface-1">
    <div
      class="flex items-center justify-between gap-2 px-3 py-2 border-b border-n-weak"
    >
      <span class="flex items-center gap-2 min-w-0 text-label text-n-slate-12">
        <span class="i-lucide-sparkles size-4 text-n-iris-11 shrink-0" />
        <span class="truncate">{{ assistantName }}</span>
      </span>
      <div class="flex items-center gap-0.5">
        <Button
          v-tooltip.top="$t('ASSISTANT.NEW_CHAT')"
          icon="i-lucide-square-pen"
          :disabled="!session.messages.length"
          slate
          ghost
          xs
          @click="clear"
        />
        <Button
          v-tooltip.top="
            isExpanded ? $t('ASSISTANT.SHRINK') : $t('ASSISTANT.EXPAND')
          "
          :icon="isExpanded ? 'i-lucide-minimize-2' : 'i-lucide-maximize-2'"
          slate
          ghost
          xs
          @click="emit('toggleExpand')"
        />
        <Button
          v-tooltip.top="$t('ASSISTANT.CLOSE')"
          icon="i-lucide-x"
          slate
          ghost
          xs
          @click="emit('close')"
        />
      </div>
    </div>

    <div
      ref="listRef"
      class="flex flex-col flex-1 min-h-0 gap-3 p-3 overflow-y-auto"
    >
      <div
        v-if="!session.messages.length"
        class="flex flex-col items-center gap-2 px-2 pt-6 text-center"
      >
        <AssistantMascot
          size="size-32"
          frame="head"
          :is-thinking="session.isLoading"
          :answer-count="answerCount"
        />
        <span class="text-heading-3 text-n-slate-12">
          {{ $t('ASSISTANT.WELCOME', { name: assistantName }) }}
        </span>
        <p class="m-0 text-body-main text-n-slate-11">
          {{
            conversationId
              ? $t('ASSISTANT.INTRO_CONVERSATION')
              : $t('ASSISTANT.INTRO')
          }}
        </p>
      </div>

      <div
        v-for="(message, index) in session.messages"
        :key="index"
        class="flex gap-2 max-w-[92%]"
        :class="message.role === 'user' ? 'self-end' : 'self-start'"
      >
        <div
          class="flex flex-col gap-1 min-w-0"
          :class="{ 'items-end': message.role === 'user' }"
        >
          <span
            v-if="message.role === 'user' || message.failed"
            class="px-3 py-2 rounded-2xl text-body-main whitespace-pre-line break-words"
            :class="[
              message.role === 'user'
                ? 'bg-n-brand text-white rounded-ee-md'
                : 'bg-n-alpha-2 text-n-slate-12 rounded-ss-md',
              { '!bg-n-ruby-3 !text-n-ruby-12': message.failed },
            ]"
          >
            {{ message.content }}
          </span>
          <div
            v-else
            v-dompurify-html="formatMessage(message.content, false, false)"
            class="px-3 py-2 rounded-2xl rounded-ss-md text-body-main break-words bg-n-alpha-2 text-n-slate-12 [&_p]:m-0 [&_p+p]:mt-2 [&_ul]:my-1 [&_ul]:list-disc [&_ul]:ps-4 [&_ol]:my-1 [&_ol]:list-decimal [&_ol]:ps-4 [&_code]:px-1 [&_code]:rounded [&_code]:bg-n-alpha-2"
          />
          <button
            v-if="
              conversationId && message.role === 'assistant' && !message.failed
            "
            type="button"
            class="flex items-center gap-1 text-label-small text-n-slate-11 hover:text-n-blue-11"
            @click="useAsReply(message.content)"
          >
            <span class="i-lucide-corner-down-left size-3" />
            {{ $t('ASSISTANT.USE_AS_REPLY') }}
          </button>
        </div>
      </div>

      <div
        v-for="action in session.pending"
        :key="action.id"
        class="flex flex-col gap-2 p-3 rounded-xl bg-n-amber-2 outline outline-1 -outline-offset-1 outline-n-amber-6"
      >
        <span class="flex items-center gap-1.5 text-label text-n-amber-12">
          <span class="i-lucide-shield-check size-4" />
          {{ $t('ASSISTANT.CONFIRM_TITLE') }}
        </span>
        <span class="text-label-small text-n-slate-12">
          {{ action.description }}
        </span>
        <ul class="m-0 ps-4 text-label-small text-n-slate-11">
          <li
            v-for="line in describeArguments(action.arguments)"
            :key="line"
            class="break-words"
          >
            {{ line }}
          </li>
        </ul>
        <div class="flex gap-2">
          <Button
            :label="$t('ASSISTANT.CONFIRM')"
            :is-loading="runningActionId === action.id"
            amber
            xs
            @click="confirm(action)"
          />
          <Button
            :label="$t('ASSISTANT.CANCEL')"
            slate
            faded
            xs
            @click="cancel(action)"
          />
        </div>
      </div>

      <div v-if="session.isLoading" class="flex items-center gap-2 self-start">
        <span
          class="flex items-center gap-1.5 px-3 py-2 rounded-2xl rounded-ss-md bg-n-alpha-2 text-label-small text-n-slate-11"
        >
          <span class="i-lucide-loader-circle size-4 animate-spin" />
          {{ $t('ASSISTANT.THINKING', { name: assistantName }) }}
        </span>
      </div>
    </div>

    <div class="flex flex-col gap-2 p-3">
      <AssistantMascot
        v-if="session.messages.length"
        size="size-14"
        frame="head"
        :is-thinking="session.isLoading"
        :answer-count="answerCount"
      />
      <div
        v-if="!session.messages.length"
        class="flex flex-col items-start gap-1.5"
      >
        <button
          v-for="suggestion in suggestions"
          :key="suggestion"
          type="button"
          class="px-3 py-1.5 rounded-2xl bg-n-alpha-2 hover:bg-n-alpha-3 text-label-small text-n-slate-12 text-start"
          @click="ask(suggestion)"
        >
          {{ suggestion }}
        </button>
      </div>
      <form
        class="flex items-end gap-2 px-3 py-2 rounded-xl outline outline-1 outline-n-weak focus-within:outline-n-brand bg-n-solid-1"
        @submit.prevent="ask()"
      >
        <textarea
          v-model="draft"
          rows="2"
          class="!mb-0 !p-0 !border-0 !bg-transparent !outline-none flex-1 resize-none max-h-32"
          :placeholder="$t('ASSISTANT.PLACEHOLDER', { name: assistantName })"
          @keydown="onKeydown"
        />
        <Button
          type="submit"
          icon="i-lucide-arrow-up"
          :is-loading="session.isLoading"
          :disabled="!draft.trim()"
          xs
        />
      </form>
      <span class="text-center text-label-small text-n-slate-10">
        {{ $t('ASSISTANT.DISCLAIMER', { name: assistantName }) }}
      </span>
    </div>
  </div>
</template>
