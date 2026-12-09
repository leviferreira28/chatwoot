<script setup>
import { computed, ref, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import { useAbortableRequest } from 'dashboard/composables/useAbortableRequest';
import { useCopilotSetting } from 'dashboard/composables/useCopilotSetting';
import TasksAPI from 'dashboard/api/captain/tasks';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { MESSAGE_TYPE } from 'shared/constants/messages';
import Button from 'dashboard/components-next/button/Button.vue';

// A reply suggested by the copilot above the composer when the customer was the last
// to write, as in ZPRO: "Use" puts it in the editor, the X dismisses it. Each customer
// message is answered once, so reopening the conversation does not ask the AI again.
const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const currentChat = useMapGetter('getSelectedChat');
const {
  copilotSetting,
  loadCopilotSetting,
  suggestionCache: suggestions,
} = useCopilotSetting();
const { run, abort, isPending } = useAbortableRequest();

const suggestion = ref('');

const lastCustomerMessageId = computed(() => {
  const messages = (currentChat.value?.messages || []).filter(message =>
    [MESSAGE_TYPE.INCOMING, MESSAGE_TYPE.OUTGOING].includes(
      message.message_type
    )
  );
  const lastMessage = messages[messages.length - 1];
  return lastMessage?.message_type === MESSAGE_TYPE.INCOMING
    ? lastMessage.id
    : null;
});

const suggestionKey = computed(
  () => `${props.conversationId}:${lastCustomerMessageId.value}`
);

const suggest = async () => {
  const key = suggestionKey.value;
  if (suggestions.has(key)) {
    suggestion.value = suggestions.get(key);
    return;
  }
  try {
    const response = await run(signal =>
      TasksAPI.replySuggestion(props.conversationId, signal)
    );
    if (!response) return;
    const message = response.data?.message || '';
    suggestions.set(key, message);
    if (key === suggestionKey.value) suggestion.value = message;
  } catch (error) {
    // A failed suggestion is not worth interrupting the agent; the menu still works
    suggestions.set(key, '');
  }
};

const dismiss = () => {
  suggestions.set(suggestionKey.value, '');
  suggestion.value = '';
};

const cancel = () => {
  abort();
  dismiss();
};

const applySuggestion = () => {
  emitter.emit(BUS_EVENTS.INSERT_INTO_RICH_EDITOR, suggestion.value);
  dismiss();
};

watch(
  suggestionKey,
  async () => {
    abort();
    suggestion.value = '';
    if (!lastCustomerMessageId.value) return;
    try {
      await loadCopilotSetting();
    } catch (error) {
      return;
    }
    const { configured, auto_suggestions: autoSuggestions } =
      copilotSetting.value;
    if (configured && autoSuggestions) suggest();
  },
  { immediate: true }
);
</script>

<template>
  <div>
    <div
      v-if="isPending || suggestion"
      class="flex items-start gap-2 mx-3 mb-2 px-3 py-2 rounded-lg border border-n-violet-6 bg-n-violet-2"
    >
      <span
        class="i-ph-sparkle-fill size-4 mt-0.5 flex-shrink-0 text-n-violet-9"
      />
      <div class="flex flex-col flex-1 min-w-0 gap-0.5">
        <span class="text-label-small text-n-violet-11">
          {{ $t('COPILOT_SUGGESTION.TITLE') }}
        </span>
        <span v-if="isPending" class="text-body-main text-n-slate-11">
          {{ $t('COPILOT_SUGGESTION.LOADING') }}
        </span>
        <p
          v-else
          class="mb-0 text-body-main text-n-slate-12 whitespace-pre-wrap"
        >
          {{ suggestion }}
        </p>
      </div>
      <Button
        v-if="!isPending"
        :label="$t('COPILOT_SUGGESTION.USE')"
        xs
        class="flex-shrink-0"
        @click="applySuggestion"
      />
      <Button
        v-tooltip.top="$t('COPILOT_SUGGESTION.DISMISS')"
        icon="i-lucide-x"
        slate
        ghost
        xs
        class="flex-shrink-0"
        @click="cancel"
      />
    </div>
  </div>
</template>
