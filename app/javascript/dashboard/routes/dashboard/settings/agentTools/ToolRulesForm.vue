<script setup>
import { computed, ref, watch } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';

// The rules of a group of tools: the numbers their fixed rules use and, where the group has
// them, the words that mark a KzPlay package, the registration settings and the Google Maps
// key. Saves only its own values.
const props = defineProps({
  numbers: { type: Array, default: () => [] },
  extras: { type: Array, default: () => [] },
  title: { type: String, default: '' },
  config: { type: Object, required: true },
  limits: { type: Object, required: true },
  isSaving: { type: Boolean, default: false },
  googleMapsKeySaved: { type: Boolean, default: false },
});

const emit = defineEmits(['save']);

const DUE_DAYS_EXAMPLE = '5=9, 10=4, 15=5, 20=6';

const numberFields = computed(() =>
  props.numbers.filter(name => props.limits[name])
);
const has = extra => props.extras.includes(extra);

const form = ref({});
const kzplayTerms = ref('');
const dueDays = ref('');
const googleMapsKey = ref('');

// "5=9, 10=4" <-> { 5: 9, 10: 4 }: due day and HubSoft's id_vencimento
const dueDaysText = days =>
  Object.entries(days || {})
    .map(([day, id]) => `${day}=${id}`)
    .join(', ');

const parseDueDays = text => {
  const days = {};
  text
    .split(',')
    .map(pair => pair.split('=').map(part => part.trim()))
    .filter(([day, id]) => day && id)
    .forEach(([day, id]) => {
      days[day] = id;
    });
  return days;
};

watch(
  () => props.config,
  config => {
    form.value = { ...config };
    kzplayTerms.value = (config.kzplay_termos || []).join(', ');
    dueDays.value = dueDaysText(config.vencimentos);
  },
  { immediate: true }
);

const save = () => {
  const values = {};
  numberFields.value.forEach(name => {
    values[name] = form.value[name] === '' ? '' : String(form.value[name]);
  });
  if (has('id_crm')) values.id_crm = form.value.id_crm || '';
  if (has('vencimentos')) values.vencimentos = parseDueDays(dueDays.value);
  if (has('kzplay_termos')) {
    values.kzplay_termos = kzplayTerms.value
      .split(',')
      .map(term => term.trim())
      .filter(Boolean);
  }
  emit('save', values, googleMapsKey.value);
  googleMapsKey.value = '';
};
</script>

<template>
  <div class="flex flex-col gap-3">
    <span v-if="title" class="text-label text-n-slate-12">{{ title }}</span>
    <div class="grid gap-3 sm:grid-cols-2">
      <label
        v-for="name in numberFields"
        :key="name"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t(`AGENT_TOOLS.SETTINGS.FIELDS.${name}`) }}
        <input
          v-model="form[name]"
          type="number"
          :min="limits[name].min"
          :max="limits[name].max"
          class="!mb-0"
        />
        <span>
          {{
            $t('AGENT_TOOLS.SETTINGS.RANGE', {
              min: limits[name].min,
              max: limits[name].max,
            })
          }}
        </span>
      </label>
      <label
        v-if="has('kzplay_termos')"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t('AGENT_TOOLS.SETTINGS.KZPLAY_TERMS') }}
        <input v-model="kzplayTerms" type="text" class="!mb-0" />
      </label>
      <label
        v-if="has('id_crm')"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t('AGENT_TOOLS.SETTINGS.CRM_ID') }}
        <input v-model="form.id_crm" type="text" class="!mb-0" />
        <span>{{ $t('AGENT_TOOLS.SETTINGS.CRM_ID_HELP') }}</span>
      </label>
      <label
        v-if="has('vencimentos')"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t('AGENT_TOOLS.SETTINGS.DUE_DAYS') }}
        <input
          v-model="dueDays"
          type="text"
          class="!mb-0"
          :placeholder="DUE_DAYS_EXAMPLE"
        />
        <span>{{ $t('AGENT_TOOLS.SETTINGS.DUE_DAYS_HELP') }}</span>
      </label>
      <label
        v-if="has('google_maps_key')"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t('AGENT_TOOLS.SETTINGS.GOOGLE_MAPS_KEY') }}
        <input
          v-model="googleMapsKey"
          type="text"
          autocomplete="off"
          spellcheck="false"
          data-1p-ignore
          data-lpignore="true"
          class="!mb-0 [-webkit-text-security:disc]"
          :placeholder="
            googleMapsKeySaved ? $t('AGENT_TOOLS.SETTINGS.KEY_SAVED') : ''
          "
        />
        <span>{{ $t('AGENT_TOOLS.SETTINGS.GOOGLE_MAPS_KEY_HELP') }}</span>
      </label>
    </div>
    <div>
      <Button
        :label="$t('AGENT_TOOLS.SETTINGS.SAVE')"
        :is-loading="isSaving"
        sm
        @click="save"
      />
    </div>
  </div>
</template>
