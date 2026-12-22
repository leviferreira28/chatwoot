<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import Icon from 'next/icon/Icon.vue';
import { useMessageContext } from './provider.js';

// Hybrid mode (KzNet): a small icon tells which way the message went out, on every
// message, grouped ones included. The tooltip says it in words.
//   linked connection · resent by the official API · sent by the official API (with why)
const { t } = useI18n();
const { contentAttributes } = useMessageContext();

const ROUTES = {
  awaiting_echo: { icon: 'i-lucide-shuffle', tone: 'text-n-iris-11' },
  confirmed: { icon: 'i-lucide-shuffle', tone: 'text-n-iris-11' },
  sent: { icon: 'i-lucide-shuffle', tone: 'text-n-iris-11' },
  official_resent: { icon: 'i-lucide-refresh-cw', tone: 'text-n-amber-11' },
  official_fallback: { icon: 'i-lucide-badge-check', tone: 'text-n-amber-11' },
};

const state = computed(() => contentAttributes.value?.hybridState);
const route = computed(() => ROUTES[state.value]);

const tooltip = computed(() => {
  if (state.value === 'official_resent') return t('HYBRID_TAG.RESENT_TOOLTIP');
  if (state.value === 'official_fallback') {
    return t('HYBRID_TAG.FALLBACK_TOOLTIP', {
      reason: contentAttributes.value?.hybridFallbackReason || '',
    });
  }
  return t('HYBRID_TAG.TOOLTIP');
});
</script>

<template>
  <span
    v-if="route"
    v-tooltip.top="tooltip"
    class="inline-flex items-center"
    :class="route.tone"
    :aria-label="tooltip"
  >
    <Icon :icon="route.icon" class="size-3" />
  </span>
</template>
