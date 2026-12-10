<script setup>
import { computed } from 'vue';

// Simple donut with its legend, for shares like conversations per team or channel
const props = defineProps({
  title: { type: String, required: true },
  items: { type: Array, default: () => [] },
});

const COLORS = [
  'rgb(var(--blue-9))',
  'rgb(var(--teal-9))',
  'rgb(var(--amber-9))',
  'rgb(var(--ruby-9))',
  'rgb(var(--violet-9))',
  'rgb(var(--iris-9))',
  'rgb(var(--slate-9))',
];
const RADIUS = 15.9155;
const CIRCUMFERENCE = 100;

const total = computed(() =>
  props.items.reduce((sum, item) => sum + item.count, 0)
);
const segments = computed(() => {
  let offset = 0;
  return props.items.map((item, index) => {
    const share = total.value ? (item.count / total.value) * CIRCUMFERENCE : 0;
    const segment = {
      ...item,
      color: COLORS[index % COLORS.length],
      dash: `${share} ${CIRCUMFERENCE - share}`,
      offset: CIRCUMFERENCE - offset + 25,
      percent: total.value ? Math.round((item.count / total.value) * 100) : 0,
    };
    offset += share;
    return segment;
  });
});
</script>

<template>
  <div
    class="flex flex-col gap-4 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
  >
    <h3 class="text-heading-3 text-n-slate-12">{{ title }}</h3>
    <p v-if="!total" class="py-10 text-center text-body-main text-n-slate-11">
      {{ $t('PAINEL.NO_DATA') }}
    </p>
    <div v-else class="flex items-center gap-6">
      <svg viewBox="0 0 42 42" class="size-36 flex-shrink-0">
        <circle
          cx="21"
          cy="21"
          :r="RADIUS"
          fill="transparent"
          stroke="rgb(var(--slate-3))"
          stroke-width="6"
        />
        <circle
          v-for="segment in segments"
          :key="segment.key"
          cx="21"
          cy="21"
          :r="RADIUS"
          fill="transparent"
          :stroke="segment.color"
          stroke-width="6"
          :stroke-dasharray="segment.dash"
          :stroke-dashoffset="segment.offset"
        >
          <title>{{ segment.label }}: {{ segment.count }}</title>
        </circle>
        <text
          x="21"
          y="23"
          text-anchor="middle"
          class="fill-n-slate-12 text-[0.5rem] font-semibold"
        >
          {{ total }}
        </text>
      </svg>
      <ul class="flex flex-col gap-1.5 m-0 p-0 list-none min-w-0">
        <li
          v-for="segment in segments"
          :key="segment.key"
          class="flex items-center gap-2 text-sm text-n-slate-12 min-w-0"
        >
          <span
            class="size-2.5 rounded-full flex-shrink-0"
            :style="{ background: segment.color }"
          />
          <span class="truncate">{{ segment.label }}</span>
          <span class="ms-auto ps-2 text-n-slate-11 tabular-nums">
            {{ segment.count }} · {{ segment.percent }}%
          </span>
        </li>
      </ul>
    </div>
  </div>
</template>
