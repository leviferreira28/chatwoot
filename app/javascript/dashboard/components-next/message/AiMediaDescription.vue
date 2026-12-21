<script setup>
import { computed, ref } from 'vue';
import { useMessageFormatter } from 'shared/composables/useMessageFormatter';

// What the media analysis (Inteligência artificial › Assistente e recursos) saw in a customer's image, PDF or video, under it
const props = defineProps({
  text: { type: String, required: true },
});

const PREVIEW_LENGTH = 200;

const { formatMessage } = useMessageFormatter();

const isExpanded = ref(false);
const isLong = computed(() => props.text.length > PREVIEW_LENGTH);
const shown = computed(() =>
  isLong.value && !isExpanded.value
    ? `${props.text.slice(0, PREVIEW_LENGTH)}…`
    : props.text
);
// The analysis comes in Markdown (bold, lists): shown formatted, not with the * marks
const shownHtml = computed(() => formatMessage(shown.value, false, false));
</script>

<template>
  <div
    class="mt-2 p-3 text-sm bg-n-alpha-1 rounded-lg break-words text-n-slate-12"
    @click.stop
  >
    <span class="flex items-center gap-1 mb-1 text-label-small text-n-slate-11">
      <span class="i-lucide-sparkles size-3" />
      {{ $t('CONVERSATION.AI_MEDIA_DESCRIPTION') }}
    </span>
    <div
      v-dompurify-html="shownHtml"
      class="[&_p]:m-0 [&_p+p]:mt-2 [&_ul]:my-1 [&_ul]:list-disc [&_ul]:ps-4 [&_ol]:my-1 [&_ol]:list-decimal [&_ol]:ps-4 [&_li]:my-0.5 [&_hr]:hidden"
    />
    <button
      v-if="isLong"
      class="block mt-1 p-0 border-0 bg-transparent text-n-slate-11 hover:text-n-slate-12 font-medium"
      @click="isExpanded = !isExpanded"
    >
      {{
        isExpanded
          ? $t('CONVERSATION.VOICE_CALL.TRANSCRIPT_SHOW_LESS')
          : $t('CONVERSATION.VOICE_CALL.TRANSCRIPT_SHOW_MORE')
      }}
    </button>
  </div>
</template>
