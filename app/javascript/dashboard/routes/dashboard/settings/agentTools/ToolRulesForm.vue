<script setup>
import { ref, watch } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';

// The numbers the tools' fixed rules use, and the words that mark a KzPlay package
const props = defineProps({
  config: { type: Object, required: true },
  limits: { type: Object, required: true },
  isSaving: { type: Boolean, default: false },
});

const emit = defineEmits(['save']);

const form = ref({});
const kzplayTerms = ref('');

watch(
  () => props.config,
  config => {
    form.value = { ...config };
    kzplayTerms.value = (config.kzplay_termos || []).join(', ');
  },
  { immediate: true }
);

const save = () => {
  const numbers = {};
  Object.keys(props.limits).forEach(name => {
    numbers[name] = form.value[name] === '' ? '' : String(form.value[name]);
  });
  emit('save', {
    ...numbers,
    kzplay_termos: kzplayTerms.value
      .split(',')
      .map(term => term.trim())
      .filter(Boolean),
  });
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
