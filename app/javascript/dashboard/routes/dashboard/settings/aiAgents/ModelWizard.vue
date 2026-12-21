<script setup>
import { computed, ref } from 'vue';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import CredentialsAPI from 'dashboard/api/credentials';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import {
  DEFAULT_REASONING_EFFORT,
  MAX_FALLBACKS,
  REASONING_EFFORTS,
  sortModels,
  startingModel,
  suggestFallbacks,
  tagsOf,
  usesReasoning,
} from './modelChoice';

// "Escolher modelo": the AI model an agent answers with, step by step. Service (one of the
// AI credentials) → model (the key's own list, labelled) → fallbacks (suggested from
// another service) → the final order, with a short test message to each model. An OpenAI
// model also gets how much it reasons before answering.
const props = defineProps({
  credentials: { type: Array, required: true },
});

const emit = defineEmits(['apply']);

const STEPS = ['provider', 'model', 'fallbacks', 'check'];
const TAG_CLASSES = {
  recommended: 'bg-n-teal-3 text-n-teal-11',
  fast: 'bg-n-blue-3 text-n-blue-11',
  smart: 'bg-n-iris-3 text-n-iris-11',
};

const dialogRef = ref(null);
const step = ref('provider');
const draft = ref({
  credential_id: '',
  model: '',
  reasoning_effort: DEFAULT_REASONING_EFFORT,
  fallbacks: [],
});
const search = ref('');
// The models of each credential, loaded once each: { id: { list, error } }
const modelsByCredential = ref({});
// Test results by position in the order: { state: 'running'|'ok'|'fail', ms, error }
const results = ref([]);
const isTesting = ref(false);

const stepIndex = computed(() => STEPS.indexOf(step.value));
const credentialOf = id => props.credentials.find(item => item.id === id);
const modelsOf = id => modelsByCredential.value[id]?.list || [];

const loadModels = async id => {
  if (!id || modelsByCredential.value[id]) return;
  modelsByCredential.value[id] = { list: [], error: '', loading: true };
  try {
    const { data } = await CredentialsAPI.models(id);
    modelsByCredential.value[id] = {
      list: sortModels(
        data.payload.filter(model => model.kind === 'text').map(m => m.id)
      ),
      error: data.error || '',
    };
  } catch {
    modelsByCredential.value[id] = { list: [], error: 'request' };
  }
};

const open = current => {
  draft.value = {
    credential_id: current.credential_id || '',
    model: current.model || '',
    reasoning_effort: current.reasoning_effort || DEFAULT_REASONING_EFFORT,
    fallbacks: current.fallbacks.map(item => ({ ...item })),
  };
  step.value = draft.value.credential_id ? 'model' : 'provider';
  search.value = '';
  results.value = [];
  loadModels(draft.value.credential_id);
  draft.value.fallbacks.forEach(item => loadModels(item.credential_id));
  dialogRef.value.open();
};

const pickCredential = async credential => {
  const changed = draft.value.credential_id !== credential.id;
  draft.value.credential_id = credential.id;
  step.value = 'model';
  await loadModels(credential.id);
  if (changed) {
    draft.value.model = startingModel(credential, modelsOf(credential.id));
  }
};

const shownModels = computed(() => {
  const term = search.value.trim().toLowerCase();
  const list = modelsOf(draft.value.credential_id);
  return term ? list.filter(model => model.includes(term)) : list;
});
// A model typed in the search that the list doesn't have
const typedModel = computed(() => {
  const term = search.value.trim();
  return term && !modelsOf(draft.value.credential_id).includes(term)
    ? term
    : '';
});
const showsReasoning = computed(() =>
  usesReasoning(credentialOf(draft.value.credential_id))
);

const modelsState = computed(
  () => modelsByCredential.value[draft.value.credential_id] || {}
);

// Entering the fallbacks for the first time: the suggestion, ready to accept or change
const openFallbacks = async () => {
  step.value = 'fallbacks';
  if (draft.value.fallbacks.length) return;
  await Promise.all(props.credentials.map(item => loadModels(item.id)));
  draft.value.fallbacks = suggestFallbacks({
    main: draft.value,
    credentials: props.credentials,
    modelsOf,
  });
};

const addFallback = () => {
  draft.value.fallbacks.push({ credential_id: '', model: '' });
};
const removeFallback = index => {
  draft.value.fallbacks.splice(index, 1);
};
const moveFallback = (index, offset) => {
  const list = draft.value.fallbacks;
  const [item] = list.splice(index, 1);
  list.splice(index + offset, 0, item);
};
const changeFallbackCredential = async fallback => {
  await loadModels(fallback.credential_id);
  fallback.model = startingModel(
    credentialOf(fallback.credential_id) || {},
    modelsOf(fallback.credential_id)
  );
};

const attempts = computed(() =>
  [
    { credential_id: draft.value.credential_id, model: draft.value.model },
    ...draft.value.fallbacks,
  ].filter(item => item.credential_id && item.model)
);

const testOne = async (attempt, index) => {
  const startedAt = Date.now();
  try {
    const { data } = await AiAgentsAPI.testModel({
      ...attempt,
      reasoning_effort: draft.value.reasoning_effort,
    });
    results.value[index] = {
      state: data.ok ? 'ok' : 'fail',
      ms: Date.now() - startedAt,
      error: data.error,
    };
  } catch {
    results.value[index] = { state: 'fail', ms: Date.now() - startedAt };
  }
};

// One after the other, so the times don't disturb each other
const testAll = async () => {
  isTesting.value = true;
  results.value = attempts.value.map(() => ({ state: 'running' }));
  await attempts.value.reduce(
    (chain, attempt, index) => chain.then(() => testOne(attempt, index)),
    Promise.resolve()
  );
  isTesting.value = false;
};

const goTo = name => {
  if (name === 'fallbacks') {
    openFallbacks();
    return;
  }
  step.value = name;
  if (name === 'check') results.value = [];
};
const next = () => goTo(STEPS[stepIndex.value + 1]);
const back = () => goTo(STEPS[stepIndex.value - 1]);

const canGoOn = computed(() => {
  if (step.value === 'provider') return Boolean(draft.value.credential_id);
  if (step.value === 'model') return Boolean(draft.value.model);
  return true;
});
// A step already reached can be opened again; the next ones need the main model
const canOpen = index =>
  index <= stepIndex.value ||
  Boolean(draft.value.credential_id && draft.value.model);

const apply = () => {
  emit('apply', {
    credential_id: draft.value.credential_id,
    model: draft.value.model,
    reasoning_effort: draft.value.reasoning_effort,
    fallbacks: draft.value.fallbacks.filter(
      item => item.credential_id && item.model
    ),
  });
  dialogRef.value.close();
};

const labelOf = item => {
  const credential = credentialOf(item.credential_id);
  return credential ? `${credential.name} · ${item.model}` : item.model;
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('AI_AGENTS.MODEL_WIZARD.TITLE')"
    width="2xl"
    overflow-y-auto
  >
    <div class="flex flex-col gap-4">
      <ol class="flex flex-wrap items-center gap-2 m-0 p-0 list-none">
        <li
          v-for="(key, index) in STEPS"
          :key="key"
          class="flex items-center gap-2"
        >
          <button
            type="button"
            class="flex items-center gap-2 px-2 py-1 rounded-lg text-label disabled:opacity-50"
            :class="
              index === stepIndex
                ? 'bg-n-brand/10 text-n-blue-11'
                : 'text-n-slate-11 hover:bg-n-alpha-2'
            "
            :disabled="!canOpen(index)"
            @click="goTo(key)"
          >
            <span
              class="grid place-content-center rounded-full size-6 text-label-small"
              :class="
                index < stepIndex
                  ? 'bg-n-teal-9 text-white'
                  : index === stepIndex
                    ? 'bg-n-brand text-white'
                    : 'bg-n-alpha-2 text-n-slate-11'
              "
            >
              <span v-if="index < stepIndex" class="i-lucide-check size-3.5" />
              <template v-else>{{ index + 1 }}</template>
            </span>
            {{ $t(`AI_AGENTS.MODEL_WIZARD.STEPS.${key}`) }}
          </button>
          <span
            v-if="index < STEPS.length - 1"
            class="i-lucide-chevron-right size-4 text-n-slate-9"
          />
        </li>
      </ol>

      <div v-if="step === 'provider'" class="flex flex-col gap-3">
        <p class="m-0 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.MODEL_WIZARD.PROVIDER_HINT') }}
        </p>
        <div v-if="credentials.length" class="grid gap-2 sm:grid-cols-2">
          <button
            v-for="credential in credentials"
            :key="credential.id"
            type="button"
            class="flex flex-col items-start gap-1 p-3 rounded-lg outline outline-1 text-start"
            :class="
              credential.id === draft.credential_id
                ? 'outline-n-brand bg-n-brand/10'
                : 'outline-n-weak hover:bg-n-alpha-2'
            "
            @click="pickCredential(credential)"
          >
            <span class="text-label text-n-slate-12">
              {{ credential.name }}
            </span>
            <span class="text-label-small text-n-slate-11">
              {{ credential.provider }}
            </span>
          </button>
        </div>
        <div
          v-else
          class="flex flex-col items-start gap-2 p-3 rounded-lg bg-n-amber-3 text-n-amber-11 text-label-small"
        >
          {{ $t('AI_AGENTS.MODEL_WIZARD.NO_CREDENTIALS') }}
          <router-link
            :to="{ name: 'credentials_index' }"
            class="underline"
            target="_blank"
          >
            {{ $t('AI_AGENTS.MODEL_WIZARD.OPEN_CREDENTIALS') }}
          </router-link>
        </div>
      </div>

      <div v-else-if="step === 'model'" class="flex flex-col gap-3">
        <p class="m-0 text-label-small text-n-slate-11">
          {{
            $t('AI_AGENTS.MODEL_WIZARD.MODEL_HINT', {
              name: credentialOf(draft.credential_id)?.name,
            })
          }}
        </p>
        <input
          v-model="search"
          type="search"
          class="!mb-0"
          :placeholder="$t('AI_AGENTS.MODEL_WIZARD.SEARCH')"
        />
        <span v-if="modelsState.error" class="text-label-small text-n-ruby-11">
          {{ $t('AI_AGENTS.MODEL_WIZARD.LIST_ERROR') }}
        </span>
        <span
          v-else-if="modelsState.loading"
          class="text-label-small text-n-slate-11"
        >
          {{ $t('AI_AGENTS.MODEL_WIZARD.LOADING') }}
        </span>
        <div class="flex flex-col gap-1 overflow-y-auto max-h-80">
          <button
            v-if="typedModel"
            type="button"
            class="flex items-center gap-2 px-3 py-2 rounded-lg text-start text-label hover:bg-n-alpha-2"
            @click="draft.model = typedModel"
          >
            <span class="i-lucide-pencil size-4 text-n-slate-11" />
            {{ $t('AI_AGENTS.MODEL_WIZARD.USE_TYPED', { model: typedModel }) }}
          </button>
          <button
            v-for="model in shownModels"
            :key="model"
            type="button"
            class="flex items-center gap-2 px-3 py-2 rounded-lg text-start"
            :class="
              model === draft.model
                ? 'bg-n-brand/10 text-n-blue-11'
                : 'hover:bg-n-alpha-2 text-n-slate-12'
            "
            @click="draft.model = model"
          >
            <span
              class="size-4"
              :class="
                model === draft.model
                  ? 'i-lucide-circle-check'
                  : 'i-lucide-circle text-n-slate-9'
              "
            />
            <span class="font-mono text-sm">{{ model }}</span>
            <span
              v-for="tag in tagsOf(model)"
              :key="tag"
              class="px-1.5 rounded text-label-small"
              :class="TAG_CLASSES[tag]"
            >
              {{ $t(`AI_AGENTS.MODEL_WIZARD.TAGS.${tag}`) }}
            </span>
          </button>
        </div>
        <span class="text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.MODEL_WIZARD.TAGS_HINT') }}
        </span>
        <div v-if="showsReasoning" class="flex flex-col gap-2 pt-1">
          <span class="text-label text-n-slate-12">
            {{ $t('AI_AGENTS.MODEL_WIZARD.REASONING_LABEL') }}
          </span>
          <div class="flex flex-wrap gap-1 p-1 rounded-lg bg-n-alpha-1 w-fit">
            <button
              v-for="effort in REASONING_EFFORTS"
              :key="effort"
              type="button"
              class="px-3 py-1 rounded-md text-label"
              :class="
                effort === draft.reasoning_effort
                  ? 'bg-n-solid-1 text-n-slate-12 shadow-sm'
                  : 'text-n-slate-11 hover:text-n-slate-12'
              "
              @click="draft.reasoning_effort = effort"
            >
              {{ $t(`AI_AGENTS.MODEL_WIZARD.REASONING.${effort}`) }}
            </button>
          </div>
          <span class="text-label-small text-n-slate-11">
            {{ $t('AI_AGENTS.MODEL_WIZARD.REASONING_HINT') }}
          </span>
        </div>
      </div>

      <div v-else-if="step === 'fallbacks'" class="flex flex-col gap-3">
        <p class="m-0 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FORM.FALLBACKS_HINT') }}
        </p>
        <div class="px-3 py-2 rounded-lg bg-n-alpha-1 text-label">
          {{ $t('AI_AGENTS.FORM.MAIN') }}: {{ labelOf(draft) }}
        </div>
        <div
          v-for="(fallback, index) in draft.fallbacks"
          :key="index"
          class="flex flex-wrap items-end gap-2 p-2 rounded-lg bg-n-alpha-1"
        >
          <span class="pb-2 text-label text-n-slate-11">{{ index + 1 }}.</span>
          <label
            class="flex flex-col flex-1 gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('AI_AGENTS.FORM.CREDENTIAL') }}
            <select
              v-model="fallback.credential_id"
              class="!mb-0"
              @change="changeFallbackCredential(fallback)"
            >
              <option value="">{{ $t('AI_AGENTS.FORM.NO_CREDENTIAL') }}</option>
              <option
                v-for="credential in credentials"
                :key="credential.id"
                :value="credential.id"
              >
                {{ credential.name }} ({{ credential.provider }})
              </option>
            </select>
          </label>
          <label
            class="flex flex-col flex-1 gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('AI_AGENTS.FORM.MODEL') }}
            <select v-model="fallback.model" class="!mb-0 font-mono">
              <option
                v-if="
                  fallback.model &&
                  !modelsOf(fallback.credential_id).includes(fallback.model)
                "
                :value="fallback.model"
              >
                {{ fallback.model }}
              </option>
              <option
                v-for="model in modelsOf(fallback.credential_id)"
                :key="model"
                :value="model"
              >
                {{ model }}
              </option>
            </select>
          </label>
          <Button
            type="button"
            icon="i-lucide-arrow-up"
            slate
            ghost
            xs
            :disabled="index === 0"
            @click="moveFallback(index, -1)"
          />
          <Button
            type="button"
            icon="i-lucide-arrow-down"
            slate
            ghost
            xs
            :disabled="index === draft.fallbacks.length - 1"
            @click="moveFallback(index, 1)"
          />
          <Button
            type="button"
            icon="i-lucide-trash-2"
            ruby
            ghost
            xs
            @click="removeFallback(index)"
          />
        </div>
        <span
          v-if="!draft.fallbacks.length"
          class="text-label-small text-n-amber-11"
        >
          {{ $t('AI_AGENTS.MODEL_WIZARD.NO_FALLBACKS') }}
        </span>
        <div>
          <Button
            v-if="draft.fallbacks.length < MAX_FALLBACKS"
            type="button"
            :label="$t('AI_AGENTS.FORM.ADD_FALLBACK')"
            icon="i-lucide-plus"
            slate
            faded
            xs
            @click="addFallback"
          />
        </div>
      </div>

      <div v-else class="flex flex-col gap-3">
        <p class="m-0 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.MODEL_WIZARD.CHECK_HINT') }}
        </p>
        <ol class="flex flex-col gap-2 m-0 p-0 list-none">
          <li
            v-for="(attempt, index) in attempts"
            :key="index"
            class="flex flex-wrap items-center gap-2 px-3 py-2 rounded-lg bg-n-alpha-1"
          >
            <span class="text-label text-n-slate-11">{{ index + 1 }}º</span>
            <span class="text-label text-n-slate-12">
              {{ labelOf(attempt) }}
            </span>
            <span class="text-label-small text-n-slate-11">
              {{
                index === 0
                  ? $t('AI_AGENTS.MODEL_WIZARD.FIRST')
                  : $t('AI_AGENTS.MODEL_WIZARD.IF_FAILS')
              }}
            </span>
            <span class="flex-1" />
            <span
              v-if="results[index]?.state === 'running'"
              class="i-lucide-loader-circle animate-spin size-4 text-n-slate-11"
            />
            <span
              v-else-if="results[index]?.state === 'ok'"
              class="text-label-small text-n-teal-11"
            >
              ✓
              {{
                $t('AI_AGENTS.MODEL_WIZARD.ANSWERED', { ms: results[index].ms })
              }}
            </span>
            <span
              v-else-if="results[index]?.state === 'fail'"
              class="text-label-small text-n-ruby-11"
            >
              ✗
              {{ results[index].error || $t('AI_AGENTS.MODEL_WIZARD.FAILED') }}
            </span>
          </li>
        </ol>
        <div>
          <Button
            type="button"
            :label="$t('AI_AGENTS.MODEL_WIZARD.TEST')"
            icon="i-lucide-play"
            slate
            faded
            sm
            :is-loading="isTesting"
            @click="testAll"
          />
        </div>
      </div>
    </div>

    <template #footer>
      <div class="flex flex-wrap items-center gap-2">
        <span class="flex-1" />
        <Button
          v-if="stepIndex > 0"
          type="button"
          :label="$t('AI_AGENTS.FORM.BACK')"
          icon="i-lucide-arrow-left"
          slate
          faded
          @click="back"
        />
        <Button
          v-if="step !== 'check'"
          type="button"
          :label="$t('AI_AGENTS.FORM.NEXT')"
          trailing-icon
          icon="i-lucide-arrow-right"
          :disabled="!canGoOn"
          @click="next"
        />
        <Button
          v-else
          type="button"
          :label="$t('AI_AGENTS.MODEL_WIZARD.APPLY')"
          icon="i-lucide-check"
          @click="apply"
        />
      </div>
    </template>
  </Dialog>
</template>
