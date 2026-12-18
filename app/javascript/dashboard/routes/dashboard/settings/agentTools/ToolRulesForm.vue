<script setup>
import { computed, ref, watch } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { GROUPS_WITH_EXTRAS, RULES_BY_GROUP } from './toolGroups';

// The rules of one group of tools: the numbers their fixed rules use and, for HubSoft, the
// words that mark a KzPlay package, the registration settings and the Google Maps key
const props = defineProps({
  group: { type: String, required: true },
  title: { type: String, required: true },
  config: { type: Object, required: true },
  limits: { type: Object, required: true },
  isSaving: { type: Boolean, default: false },
  googleMapsKeySaved: { type: Boolean, default: false },
});

const emit = defineEmits(['save']);

const numberFields = computed(() =>
  (RULES_BY_GROUP[props.group] || []).filter(name => props.limits[name])
);
const hasExtras = computed(() => GROUPS_WITH_EXTRAS.includes(props.group));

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
  if (hasExtras.value) {
    values.id_crm = form.value.id_crm || '';
    values.vencimentos = parseDueDays(dueDays.value);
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
  <section class="flex flex-col gap-3">
    <div class="flex flex-col gap-0.5">
      <h3 class="m-0 text-heading-3 text-n-slate-12">
        {{ title }}
      </h3>
      <span class="text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.SETTINGS.HELP') }}
      </span>
    </div>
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
    </div>
    <label
      v-if="hasExtras"
      class="flex flex-col gap-1 text-label-small text-n-slate-11"
    >
      {{ $t('AGENT_TOOLS.SETTINGS.KZPLAY_TERMS') }}
      <input v-model="kzplayTerms" type="text" class="!mb-0" />
    </label>
    <div v-if="hasExtras" class="grid gap-3 sm:grid-cols-2">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.SETTINGS.CRM_ID') }}
        <input v-model="form.id_crm" type="text" class="!mb-0" />
        <span>{{ $t('AGENT_TOOLS.SETTINGS.CRM_ID_HELP') }}</span>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.SETTINGS.DUE_DAYS') }}
        <input
          v-model="dueDays"
          type="text"
          class="!mb-0"
          placeholder="5=9, 10=4, 15=5, 20=6"
        />
        <span>{{ $t('AGENT_TOOLS.SETTINGS.DUE_DAYS_HELP') }}</span>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.SETTINGS.GOOGLE_MAPS_KEY') }}
        <input
          v-model="googleMapsKey"
          type="password"
          autocomplete="off"
          class="!mb-0"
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
  </section>
</template>
