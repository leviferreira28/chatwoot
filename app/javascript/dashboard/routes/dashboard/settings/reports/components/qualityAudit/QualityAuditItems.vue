<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { AUDIT_CLASSES, CLASS_TEXT } from 'dashboard/helper/qualityAudit';
import Select from 'dashboard/components-next/select/Select.vue';

// Every conversation of the month, filtered by attendant, team or class; a click opens it
const props = defineProps({
  items: { type: Array, required: true },
});
const emit = defineEmits(['openItem']);

const agentId = defineModel('agentId', { type: [Number, String], default: '' });
const teamId = defineModel('teamId', { type: [Number, String], default: '' });
const classification = defineModel('classification', {
  type: String,
  default: '',
});

const { t } = useI18n();

const uniqueOptions = (key, emptyLabel) => {
  const seen = new Map();
  props.items.forEach(item => {
    if (item[key].id && !seen.has(item[key].id))
      seen.set(item[key].id, item[key].name);
  });
  return [
    { value: '', label: emptyLabel },
    ...[...seen]
      .map(([value, label]) => ({ value, label }))
      .sort((a, b) => a.label.localeCompare(b.label)),
  ];
};
const agentOptions = computed(() =>
  uniqueOptions('user', t('QUALITY_AUDIT.FILTERS.ALL_AGENTS'))
);
const teamOptions = computed(() =>
  uniqueOptions('team', t('QUALITY_AUDIT.FILTERS.ALL_TEAMS'))
);
const classOptions = computed(() => [
  { value: '', label: t('QUALITY_AUDIT.FILTERS.ALL_CLASSES') },
  ...AUDIT_CLASSES.map(name => ({
    value: name,
    label: t(`QUALITY_AUDIT.CLASSES.${name}`),
  })),
  { value: 'failed', label: t('QUALITY_AUDIT.FILTERS.FAILED') },
]);

const filtered = computed(() =>
  props.items
    .filter(item => !agentId.value || item.user.id === Number(agentId.value))
    .filter(item => !teamId.value || item.team.id === Number(teamId.value))
    .filter(item => {
      if (!classification.value) return true;
      if (classification.value === 'failed') return item.status === 'failed';
      return item.classification === classification.value;
    })
    .sort((a, b) => (a.score ?? 101) - (b.score ?? 101))
);
</script>

<template>
  <section class="flex flex-col gap-3">
    <div class="flex flex-wrap items-center gap-3">
      <h2 class="text-heading-2 text-n-slate-12 me-auto">
        {{ $t('QUALITY_AUDIT.ITEMS', { count: filtered.length }) }}
      </h2>
      <Select v-model="agentId" :options="agentOptions" />
      <Select v-model="teamId" :options="teamOptions" />
      <Select v-model="classification" :options="classOptions" />
    </div>
    <table class="w-full text-body-main">
      <thead>
        <tr class="text-label-small text-n-slate-11">
          <th class="py-1 text-start">
            {{ $t('QUALITY_AUDIT.TABLE.CONVERSATION') }}
          </th>
          <th class="py-1 text-start">{{ $t('QUALITY_AUDIT.TABLE.AGENT') }}</th>
          <th class="py-1 text-start">{{ $t('QUALITY_AUDIT.TABLE.TEAM') }}</th>
          <th class="py-1 text-end">{{ $t('QUALITY_AUDIT.TABLE.SCORE') }}</th>
          <th class="py-1 text-start ps-3">
            {{ $t('QUALITY_AUDIT.TABLE.CLASS') }}
          </th>
          <th class="py-1 text-start">
            {{ $t('QUALITY_AUDIT.TABLE.FLAGGED') }}
          </th>
        </tr>
      </thead>
      <tbody>
        <tr
          v-for="item in filtered"
          :key="item.id"
          class="border-t border-n-weak cursor-pointer hover:bg-n-alpha-1"
          @click="emit('openItem', item.id)"
        >
          <td class="py-2 font-medium">#{{ item.conversation_id }}</td>
          <td class="py-2">{{ item.user.name }}</td>
          <td class="py-2 text-n-slate-11">{{ item.team.name || '—' }}</td>
          <td
            class="py-2 text-end font-medium tabular-nums"
            :class="CLASS_TEXT[item.classification]"
          >
            {{ item.score ?? '—' }}
          </td>
          <td class="py-2 ps-3" :class="CLASS_TEXT[item.classification]">
            <template v-if="item.status === 'done'">
              {{ $t(`QUALITY_AUDIT.CLASSES.${item.classification}`) }}
              <span v-if="item.audio_limited" class="text-n-slate-10">
                {{ $t('QUALITY_AUDIT.AUDIO') }}
              </span>
            </template>
            <span v-else class="text-n-slate-10">{{
              $t(`QUALITY_AUDIT.STATUS.${item.status}`)
            }}</span>
          </td>
          <td class="py-2 text-n-slate-11 truncate max-w-xs">
            {{ item.flagged.slice(0, 2).join(', ') || '—' }}
          </td>
        </tr>
      </tbody>
    </table>
  </section>
</template>
