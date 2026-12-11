<script setup>
import { onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useDebounceFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useJumpToMessage } from 'dashboard/composables/useJumpToMessage';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import { messageStamp } from 'shared/helpers/timeHelper';

// Search for text in the messages of the conversation, like ZPRO's: the matches, latest
// first, and a click takes the agent to the message
const props = defineProps({
  conversationId: { type: Number, required: true },
});

const emit = defineEmits(['close']);

const MIN_QUERY_LENGTH = 2;
const SEARCH_DELAY_MS = 400;

const { t } = useI18n();
const { jumpToMessage } = useJumpToMessage();

const inputRef = ref(null);
const query = ref('');
const results = ref([]);
const isSearching = ref(false);
const hasSearched = ref(false);

const search = useDebounceFn(async () => {
  const text = query.value.trim();
  if (text.length < MIN_QUERY_LENGTH) {
    results.value = [];
    hasSearched.value = false;
    return;
  }
  isSearching.value = true;
  try {
    const { data } = await ConversationToolsAPI.searchMessages(
      props.conversationId,
      text
    );
    results.value = data.payload;
    hasSearched.value = true;
  } catch (error) {
    useAlert(t('CONVERSATION_SEARCH.ERROR'));
  } finally {
    isSearching.value = false;
  }
}, SEARCH_DELAY_MS);

const open = async result => {
  const found = await jumpToMessage(props.conversationId, result.id);
  if (!found) useAlert(t('CONVERSATION_SEARCH.TOO_OLD'));
};

const senderLabel = result =>
  result.sender_name ||
  (result.message_type === 'incoming'
    ? t('CONVERSATION_SEARCH.CUSTOMER')
    : t('CONVERSATION_SEARCH.AGENT'));

watch(query, search);
watch(
  () => props.conversationId,
  () => {
    query.value = '';
    results.value = [];
  }
);

onMounted(() => inputRef.value?.focus());
</script>

<template>
  <div
    class="absolute z-20 top-full mt-1 end-0 w-80 max-w-[90vw] flex flex-col gap-2 p-2 rounded-xl border border-n-weak bg-n-solid-2 shadow-lg"
    @keydown.esc="emit('close')"
  >
    <div class="flex items-center gap-1.5">
      <span class="i-lucide-search size-4 text-n-slate-11 flex-shrink-0" />
      <input
        ref="inputRef"
        v-model="query"
        type="search"
        class="!mb-0 flex-1 min-w-0 !py-1 text-sm"
        :placeholder="$t('CONVERSATION_SEARCH.PLACEHOLDER')"
      />
      <button
        type="button"
        class="grid place-content-center size-7 rounded-lg text-n-slate-11 hover:bg-n-alpha-2"
        :aria-label="$t('CONVERSATION_SEARCH.CLOSE')"
        @click="emit('close')"
      >
        <span class="i-lucide-x size-4" />
      </button>
    </div>
    <p v-if="isSearching" class="mb-0 px-1 text-label-small text-n-slate-11">
      {{ $t('CONVERSATION_SEARCH.SEARCHING') }}
    </p>
    <p
      v-else-if="hasSearched && !results.length"
      class="mb-0 px-1 text-label-small text-n-slate-11"
    >
      {{ $t('CONVERSATION_SEARCH.EMPTY') }}
    </p>
    <ul
      v-if="results.length"
      class="flex flex-col gap-1 max-h-80 overflow-y-auto mb-0 list-none"
    >
      <li v-for="result in results" :key="result.id">
        <button
          type="button"
          class="w-full flex flex-col gap-0.5 p-2 text-start rounded-lg hover:bg-n-alpha-2"
          @click="open(result)"
        >
          <span class="flex justify-between gap-2 text-label-small">
            <span class="truncate text-n-slate-12">
              {{ senderLabel(result) }}
            </span>
            <span class="flex-shrink-0 text-n-slate-11">
              {{ messageStamp(result.created_at, 'dd/MM/yy HH:mm') }}
            </span>
          </span>
          <span class="text-sm text-n-slate-11 line-clamp-2 break-words">
            {{ result.content }}
          </span>
        </button>
      </li>
    </ul>
  </div>
</template>
