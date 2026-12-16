<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import AssistantAPI from 'dashboard/api/assistant';
import {
  assistantSession,
  describeArguments,
} from 'dashboard/composables/useAssistant';
import Button from 'dashboard/components-next/button/Button.vue';

// The agent's chat with the assistant: questions, answers, and the actions it wants to take,
// which only run after Confirmar. Inside a conversation it knows the conversation and its
// answers can go to the reply box.
const props = defineProps({
  conversationId: { type: [Number, String], default: null },
});

const { t } = useI18n();

const session = computed(() => assistantSession(props.conversationId));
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
  <div class="flex flex-col w-full h-full min-h-0">
    <div
      class="flex items-center justify-between gap-2 px-3 py-2 border-b border-n-weak"
    >
      <span class="flex items-center gap-1.5 text-label text-n-slate-12">
        <span class="i-lucide-sparkles size-4 text-n-iris-11" />
        {{ $t('ASSISTANT.TITLE') }}
      </span>
      <Button
        v-if="session.messages.length"
        v-tooltip.top="$t('ASSISTANT.CLEAR')"
        icon="i-lucide-eraser"
        slate
        ghost
        xs
        @click="clear"
      />
    </div>

    <div
      ref="listRef"
      class="flex flex-col flex-1 min-h-0 gap-2 p-3 overflow-y-auto"
    >
      <div v-if="!session.messages.length" class="flex flex-col gap-2">
        <p class="m-0 text-body-main text-n-slate-11">
          {{
            conversationId
              ? $t('ASSISTANT.INTRO_CONVERSATION')
              : $t('ASSISTANT.INTRO')
          }}
        </p>
        <button
          v-for="suggestion in suggestions"
          :key="suggestion"
          type="button"
          class="self-start px-2.5 py-1.5 rounded-lg bg-n-alpha-2 hover:bg-n-alpha-3 text-label-small text-n-slate-12 text-start"
          @click="ask(suggestion)"
        >
          {{ suggestion }}
        </button>
      </div>

      <div
        v-for="(message, index) in session.messages"
        :key="index"
        class="flex flex-col gap-1 max-w-[90%]"
        :class="message.role === 'user' ? 'self-end items-end' : 'self-start'"
      >
        <span
          class="px-3 py-2 rounded-xl text-body-main whitespace-pre-line break-words"
          :class="[
            message.role === 'user'
              ? 'bg-n-brand text-white'
              : 'bg-n-alpha-2 text-n-slate-12',
            { 'bg-n-ruby-3 text-n-ruby-12': message.failed },
          ]"
        >
          {{ message.content }}
        </span>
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

      <span
        v-if="session.isLoading"
        class="self-start flex items-center gap-1.5 px-3 py-2 text-label-small text-n-slate-11"
      >
        <span class="i-lucide-loader-circle size-4 animate-spin" />
        {{ $t('ASSISTANT.THINKING') }}
      </span>
    </div>

    <form
      class="flex items-end gap-2 p-3 border-t border-n-weak"
      @submit.prevent="ask()"
    >
      <textarea
        v-model="draft"
        rows="2"
        class="!mb-0 flex-1 resize-none"
        :placeholder="$t('ASSISTANT.PLACEHOLDER')"
        @keydown="onKeydown"
      />
      <Button
        type="submit"
        icon="i-lucide-send-horizontal"
        :is-loading="session.isLoading"
        :disabled="!draft.trim()"
        sm
      />
    </form>
  </div>
</template>
