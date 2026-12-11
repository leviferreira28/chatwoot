<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import BaseBubble from './Base.vue';
import { useMessageContext } from '../provider.js';
import { MESSAGE_TYPES } from '../constants.js';
import {
  buildInteractiveView,
  formatPixAmount,
} from '../helpers/interactiveMessage.js';
import { copyTextToClipboard } from 'shared/helpers/clipboard';

const { content, contentType, contentAttributes, messageType } =
  useMessageContext();
const { t } = useI18n();

const view = computed(() =>
  buildInteractiveView({
    content: content.value,
    contentType: contentType.value,
    contentAttributes: contentAttributes.value,
    isOutgoing: messageType.value === MESSAGE_TYPES.OUTGOING,
  })
);

const copyPixCode = async () => {
  await copyTextToClipboard(view.value.code);
  useAlert(t('INTERACTIVE_BUBBLE.PIX_COPIED'));
};
</script>

<template>
  <BaseBubble
    v-if="view"
    class="py-3 min-w-64 max-w-sm"
    data-bubble-name="interactive"
  >
    <div
      v-if="view.type === 'pix'"
      class="mx-3 mb-3 overflow-hidden rounded-lg bg-n-alpha-black1"
    >
      <p class="py-4 text-2xl font-semibold text-center">
        {{ formatPixAmount(view.amount) }}
      </p>
      <div
        class="flex items-center justify-between gap-3 px-3 py-2 bg-n-alpha-1"
      >
        <div class="min-w-0">
          <p class="font-medium">{{ t('INTERACTIVE_BUBBLE.PAY_WITH') }}</p>
          <p class="text-xs text-n-slate-11">
            {{ t('INTERACTIVE_BUBBLE.PIX_REQUEST') }}
          </p>
        </div>
        <span class="i-ph-pix-logo-fill size-6 shrink-0 text-n-teal-10" />
      </div>
    </div>
    <div
      v-if="view.type === 'location'"
      class="flex items-center gap-2 px-4 mb-1 font-medium"
    >
      <span class="i-lucide-map-pin size-4 shrink-0 text-n-ruby-10" />
      <span class="break-words">{{ view.body }}</span>
    </div>
    <p v-else-if="view.body" class="px-4 whitespace-pre-wrap break-words">
      {{ view.body }}
    </p>
    <div class="mt-3 border-t border-n-alpha-2">
      <button
        v-if="view.type === 'pix'"
        type="button"
        class="flex items-center justify-center w-full gap-2 pt-2 font-medium text-n-teal-11"
        @click="copyPixCode"
      >
        <span class="i-lucide-copy size-4" />
        {{ t('INTERACTIVE_BUBBLE.COPY_PIX') }}
      </button>
      <a
        v-else-if="view.type === 'cta_url' || view.type === 'location'"
        :href="view.url"
        target="_blank"
        rel="noopener noreferrer"
        class="flex items-center justify-center gap-2 pt-2 font-medium text-n-teal-11"
      >
        <span class="i-lucide-external-link size-4" />
        {{
          view.type === 'location'
            ? t('INTERACTIVE_BUBBLE.OPEN_MAP')
            : view.label
        }}
      </a>
      <p
        v-else-if="view.type === 'location_request'"
        class="flex items-center justify-center gap-2 pt-2 font-medium text-n-teal-11"
      >
        <span class="i-lucide-map-pin size-4" />
        {{ t('INTERACTIVE_BUBBLE.SEND_LOCATION') }}
      </p>
      <template v-else-if="view.type === 'buttons'">
        <p
          v-for="(option, index) in view.options"
          :key="option"
          class="flex items-center justify-center gap-2 pt-2 font-medium text-n-teal-11"
          :class="{ 'mt-2 border-t border-n-alpha-2': index > 0 }"
        >
          <span class="i-lucide-reply size-4" />
          {{ option }}
        </p>
      </template>
      <template v-else-if="view.type === 'list'">
        <p
          class="flex items-center justify-center gap-2 pt-2 font-medium text-n-teal-11"
        >
          <span class="i-lucide-list size-4" />
          {{
            t('INTERACTIVE_BUBBLE.LIST_OPTIONS', { count: view.options.length })
          }}
        </p>
        <ul class="px-4 mt-2 text-xs text-n-slate-11 list-disc ps-8">
          <li v-for="option in view.options" :key="option">{{ option }}</li>
        </ul>
      </template>
    </div>
  </BaseBubble>
</template>
