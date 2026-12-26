<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import ZapsignAPI from 'dashboard/api/zapsign';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// The contract models: for each kind of term (internet SCM, Combo, Móvel), the ZapSign model
// the AI agents' gerar_contrato fills and the values that are the same in every contract of
// it (also used in a manual send of that model). Picking a model brings its fields; the
// fixed values the n8n flow used come suggested when the model has those fields.
const props = defineProps({
  models: { type: Object, default: () => ({}) },
  isSaving: { type: Boolean, default: false },
});

const emit = defineEmits(['save']);

const GROUPS = ['scm', 'combo', 'movel'];
// Fixed in every term by the n8n flow; offered when the chosen model has the field
const SUGGESTED_FIXED = {
  '{{versao_contrato_scm}}': 'SCM-2024.12',
  '{{data_vigencia_contrato_scm}}': '06/12/2024',
  '{{url_central_assinante}}': 'https://central.kznet.hubsoft.com.br',
  '{{sms_mensais_movel}}': '100',
  '{{valor_reposicao_chip}}': '15',
  '{{autoriza_mensagens_publicitarias}}': 'Sim',
};

const templates = ref([]);
const loadError = ref('');
const forms = ref({});
// The fields of each chosen model: { scm: [{ variable, label }] }
const fieldsByGroup = ref({});
const newFixed = ref({});

const emptyModel = () => ({ modelo: '', nome: '', fixos: {} });

const loadFields = async (group, token) => {
  if (!token) {
    fieldsByGroup.value[group] = [];
    return;
  }
  try {
    const { data } = await ZapsignAPI.template(token);
    fieldsByGroup.value[group] = data.fields;
  } catch (error) {
    fieldsByGroup.value[group] = [];
  }
};

watch(
  () => props.models,
  saved => {
    const result = {};
    GROUPS.forEach(group => {
      const model = (saved || {})[group] || {};
      result[group] = { ...emptyModel(), ...model, fixos: { ...model.fixos } };
    });
    forms.value = result;
  },
  { immediate: true }
);

const suggest = group => {
  const model = forms.value[group];
  if (Object.keys(model.fixos).length) return;
  (fieldsByGroup.value[group] || []).forEach(({ variable }) => {
    if (SUGGESTED_FIXED[variable])
      model.fixos[variable] = SUGGESTED_FIXED[variable];
  });
};

const pickModel = async (group, token) => {
  const model = forms.value[group];
  model.modelo = token;
  model.nome = templates.value.find(item => item.token === token)?.name || '';
  model.fixos = {};
  await loadFields(group, token);
  suggest(group);
};

const labelOf = (group, variable) =>
  (fieldsByGroup.value[group] || []).find(field => field.variable === variable)
    ?.label || variable;

const freeFields = group =>
  (fieldsByGroup.value[group] || []).filter(
    field => !(field.variable in forms.value[group].fixos)
  );

const addFixed = group => {
  const variable = newFixed.value[group];
  if (!variable) return;
  forms.value[group].fixos[variable] = '';
  newFixed.value[group] = undefined;
};

const removeFixed = (group, variable) => {
  delete forms.value[group].fixos[variable];
};

const hasTemplates = computed(() => templates.value.length > 0);

const save = () => {
  const contratos = {};
  GROUPS.forEach(group => {
    const { modelo, nome, fixos } = forms.value[group];
    if (modelo) contratos[group] = { modelo, nome, fixos };
  });
  emit('save', contratos);
};

onMounted(async () => {
  try {
    const { data } = await ZapsignAPI.templates();
    templates.value = data.payload;
  } catch (error) {
    loadError.value = error?.response?.data?.error || '';
  }
  GROUPS.forEach(group => loadFields(group, forms.value[group].modelo));
});
</script>

<template>
  <div class="flex flex-col gap-3">
    <span class="flex items-center gap-2 text-label text-n-slate-12">
      {{ $t('AGENT_TOOLS.CONTRACTS.TITLE') }}
      <HelpTip
        :title="$t('AGENT_TOOLS.CONTRACTS.TITLE')"
        :text="$t('AGENT_TOOLS.CONTRACTS.HELP')"
      />
    </span>
    <p v-if="!hasTemplates" class="text-label-small text-n-ruby-11">
      {{ loadError || $t('AGENT_TOOLS.CONTRACTS.NO_TEMPLATES') }}
    </p>

    <div
      v-for="group in GROUPS"
      :key="group"
      class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1"
    >
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        <span class="text-label text-n-slate-12">
          {{ $t(`AGENT_TOOLS.CONTRACTS.GROUPS.${group}`) }}
        </span>
        <select
          :value="forms[group].modelo"
          class="!mb-0"
          :disabled="!hasTemplates"
          @change="pickModel(group, $event.target.value)"
        >
          <option value="">{{ $t('AGENT_TOOLS.CONTRACTS.NO_MODEL') }}</option>
          <option
            v-if="
              forms[group].modelo &&
              !templates.some(item => item.token === forms[group].modelo)
            "
            :value="forms[group].modelo"
          >
            {{ forms[group].nome || forms[group].modelo }}
          </option>
          <option
            v-for="item in templates"
            :key="item.token"
            :value="item.token"
          >
            {{ item.name }}
          </option>
        </select>
      </label>

      <template v-if="forms[group].modelo">
        <span class="text-label-small text-n-slate-11">
          {{ $t('AGENT_TOOLS.CONTRACTS.FIXED') }}
        </span>
        <div
          v-for="(value, variable) in forms[group].fixos"
          :key="variable"
          class="flex items-center gap-2"
        >
          <span
            class="w-2/5 truncate text-label-small text-n-slate-12"
            :title="variable"
          >
            {{ labelOf(group, variable) }}
          </span>
          <input
            v-model="forms[group].fixos[variable]"
            type="text"
            class="flex-1 !mb-0"
          />
          <Button
            icon="i-lucide-x"
            slate
            ghost
            xs
            :title="$t('AGENT_TOOLS.CONTRACTS.REMOVE')"
            @click="removeFixed(group, variable)"
          />
        </div>
        <div v-if="freeFields(group).length" class="flex items-center gap-2">
          <select v-model="newFixed[group]" class="flex-1 !mb-0">
            <option :value="undefined" disabled>
              {{ $t('AGENT_TOOLS.CONTRACTS.ADD_FIXED') }}
            </option>
            <option
              v-for="field in freeFields(group)"
              :key="field.variable"
              :value="field.variable"
            >
              {{ field.label }}
            </option>
          </select>
          <Button
            :label="$t('AGENT_TOOLS.CONTRACTS.ADD')"
            icon="i-lucide-plus"
            slate
            faded
            xs
            :disabled="!newFixed[group]"
            @click="addFixed(group)"
          />
        </div>
      </template>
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
