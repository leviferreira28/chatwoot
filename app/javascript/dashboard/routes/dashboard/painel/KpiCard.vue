<script setup>
import { computed } from 'vue';
import { percentChange } from 'dashboard/helper/painel';

// One number of the dashboard with its change against the previous period. For times,
// going down is good, so the colors flip.
const props = defineProps({
  label: { type: String, required: true },
  hint: { type: String, default: '' },
  icon: { type: String, required: true },
  value: { type: String, required: true },
  current: { type: Number, default: null },
  previous: { type: Number, default: null },
  lowerIsBetter: { type: Boolean, default: false },
});

const change = computed(() => percentChange(props.current, props.previous));
const isGood = computed(() =>
  props.lowerIsBetter ? change.value < 0 : change.value > 0
);
</script>

<template>
  <div
    class="flex flex-col gap-2 p-4 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
  >
    <div class="flex items-start justify-between gap-2">
      <span class="text-label-small text-n-slate-11">{{ label }}</span>
      <span
        class="grid place-content-center size-8 rounded-lg bg-n-alpha-2 text-n-slate-11"
      >
        <span class="size-4" :class="icon" />
      </span>
    </div>
    <span class="text-2xl font-semibold tabular-nums text-n-slate-12">
      {{ value }}
    </span>
    <span
      v-if="change !== null"
      class="flex items-center gap-1 text-xs"
      :class="isGood ? 'text-n-teal-11' : 'text-n-ruby-11'"
    >
      <span
        class="size-3.5"
        :class="change >= 0 ? 'i-lucide-trending-up' : 'i-lucide-trending-down'"
      />
      {{ $t('PAINEL.VS_PREVIOUS', { percent: Math.abs(change) }) }}
    </span>
    <span v-else class="text-xs text-n-slate-10">
      {{ $t('PAINEL.NO_COMPARISON') }}
    </span>
    <span v-if="hint" class="text-xs text-n-slate-10">{{ hint }}</span>
  </div>
</template>
