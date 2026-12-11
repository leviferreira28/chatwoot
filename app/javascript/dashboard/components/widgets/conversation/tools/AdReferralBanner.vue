<script setup>
import { computed } from 'vue';
import { adFreeWindowEnd, adReferral } from 'dashboard/helper/adReferral';

// Above the reply box, like ZPRO: the conversation came from an ad and until when the
// templates go free of charge
const props = defineProps({
  conversation: { type: Object, required: true },
});

const referral = computed(() => adReferral(props.conversation));
const windowEnd = computed(() => adFreeWindowEnd(referral.value));
const isOpen = computed(() => windowEnd.value && windowEnd.value > new Date());
const deadline = computed(() =>
  windowEnd.value?.toLocaleString([], {
    day: '2-digit',
    month: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
  })
);
</script>

<template>
  <div
    v-show="referral && isOpen"
    class="flex items-center gap-2 mx-2 mt-2 px-3 py-1.5 rounded-lg bg-n-teal-3 text-n-teal-11 text-xs"
  >
    <span class="i-lucide-megaphone size-3.5 flex-shrink-0" />
    <span class="font-medium">{{ $t('AD_REFERRAL.BANNER_TITLE') }}</span>
    <span class="text-n-teal-12">
      {{ $t('AD_REFERRAL.BANNER_DEADLINE', { deadline }) }}
    </span>
    <span
      v-if="referral.headline"
      v-tooltip.top="referral.headline"
      class="i-lucide-info size-3.5 flex-shrink-0 cursor-help"
    />
  </div>
</template>
