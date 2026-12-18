<script setup>
import { ref, watch } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';

// The numbers the tools' fixed rules use, and the words that mark a KzPlay package
const props = defineProps({
  config: { type: Object, required: true },
  limits: { type: Object, required: true },
  isSaving: { type: Boolean, default: false },
  googleMapsKeySaved: { type: Boolean, default: false },
});

const emit = defineEmits(['save']);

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
  const numbers = {};
  Object.keys(props.limits).forEach(name => {
    numbers[name] = form.value[name] === '' ? '' : String(form.value[name]);
  });
  emit(
    'save',
    {
      ...numbers,
      id_crm: form.value.id_crm || '',
      vencimentos: parseDueDays(dueDays.value),
      kzplay_termos: kzplayTerms.value
        .split(',')
        .map(term => term.trim())
        .filter(Boolean),
    },
    googleMapsKey.value
  );
  googleMapsKey.value = '';
};
</script>

<template>
  <section class="flex flex-col gap-3">
    <div class="flex flex-col gap-0.5">
      <h3 class="m-0 text-heading-3 text-n-slate-12">
        {{ $t('AGENT_TOOLS.SETTINGS.TITLE') }}
      </h3>
      <span class="text-label-small text-n-slate-11">
        {{ $t('AGENT_TOOLS.SETTINGS.HELP') }}
      </span>
    </div>
    <div class="grid gap-3 sm:grid-cols-2">
      <label
        v-for="(limit, name) in limits"
        :key="name"
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t(`AGENT_TOOLS.SETTINGS.FIELDS.${name}`) }}
        <input
          v-model="form[name]"
          type="number"
          :min="limit.min"
          :max="limit.max"
          class="!mb-0"
        />
        <span>
          {{
            $t('AGENT_TOOLS.SETTINGS.RANGE', { min: limit.min, max: limit.max })
          }}
        </span>
      </label>
    </div>
    <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
      {{ $t('AGENT_TOOLS.SETTINGS.KZPLAY_TERMS') }}
      <input v-model="kzplayTerms" type="text" class="!mb-0" />
    </label>
    <div class="grid gap-3 sm:grid-cols-2">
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
