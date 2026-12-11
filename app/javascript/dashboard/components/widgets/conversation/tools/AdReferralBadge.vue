<script setup>
import { computed } from 'vue';
import { adReferral } from 'dashboard/helper/adReferral';

const props = defineProps({
  conversation: { type: Object, required: true },
  iconOnly: { type: Boolean, default: false },
});

const referral = computed(() => adReferral(props.conversation));
const tooltip = computed(() =>
  [referral.value?.headline, referral.value?.source_url]
    .filter(Boolean)
    .join(' · ')
);
</script>

<template>
  <span
    v-show="referral"
    v-tooltip.top="tooltip || $t('AD_REFERRAL.BADGE')"
    class="inline-flex items-center flex-shrink-0 gap-0.5 rounded-md text-n-amber-11"
    :class="iconOnly ? '' : 'px-1.5 py-px bg-n-amber-3 text-xxs font-medium'"
  >
    <span class="i-lucide-megaphone size-3" />
    <span v-if="!iconOnly">{{ $t('AD_REFERRAL.BADGE') }}</span>
  </span>
</template>
