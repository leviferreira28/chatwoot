<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentFiltersAPI from 'dashboard/api/aiAgentFilters';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// "Filtros de mensagens", opened from the screen's header: each line reads as a sentence (when the message is X, on the first
// or any message, do Y), edited in place. A message caught here never reaches the AI.
const props = defineProps({
  channels: { type: Array, required: true },
});

const MATCH_TYPES = [
  'exact',
  'contains',
  'starts_with',
  'only_emoji',
  'sticker',
];
const SHAPE_TYPES = ['only_emoji', 'sticker'];
const SCOPES = ['first', 'any'];
const ACTIONS = ['ignore', 'close', 'reply', 'handoff', 'reset'];

const { t } = useI18n();

const dialogRef = ref(null);
const filters = ref([]);
const editing = ref(null);
const form = ref({});
const isSaving = ref(false);

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('AI_AGENTS.FILTERS.ERROR');

const load = async () => {
  const { data } = await AiAgentFiltersAPI.get();
  filters.value = data.payload;
};

const channelName = id =>
  props.channels.find(channel => channel.inbox_id === id)?.name || id;

const open = filter => {
  editing.value = filter.id || 'new';
  form.value = {
    match_type: filter.match_type || 'exact',
    pattern: filter.pattern || '',
    scope: filter.scope || 'any',
    filter_action: filter.filter_action || 'ignore',
    reply_text: filter.reply_text || '',
    inbox_ids: [...(filter.inbox_ids || [])],
    phones: (filter.phones || []).join(', '),
    active: filter.active !== false,
  };
};

const payload = () => ({
  ...form.value,
  phones: form.value.phones
    .split(',')
    .map(phone => phone.trim())
    .filter(Boolean),
});

const save = async () => {
  isSaving.value = true;
  try {
    if (editing.value === 'new') {
      await AiAgentFiltersAPI.create({ ai_agent_filter: payload() });
    } else {
      await AiAgentFiltersAPI.update(editing.value, {
        ai_agent_filter: payload(),
      });
    }
    editing.value = null;
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSaving.value = false;
  }
};

const toggle = async (filter, active) => {
  try {
    await AiAgentFiltersAPI.update(filter.id, { ai_agent_filter: { active } });
    filter.active = active;
  } catch (error) {
    useAlert(errorOf(error));
  }
};

const remove = async filter => {
  try {
    await AiAgentFiltersAPI.delete(filter.id);
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  }
};

const openDialog = async () => {
  editing.value = null;
  dialogRef.value.open();
  await load();
};

defineExpose({ open: openDialog });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('AI_AGENTS.FILTERS.TITLE')"
    :description="$t('AI_AGENTS.FILTERS.HELP')"
    :show-cancel-button="false"
    :show-confirm-button="false"
    width="4xl"
    overflow-y-auto
  >
    <div class="flex flex-col gap-3">
      <div>
        <Button
          type="button"
          :label="$t('AI_AGENTS.FILTERS.NEW')"
          icon="i-lucide-plus"
          sm
          @click="open({})"
        />
      </div>

      <template
        v-for="filter in [
          ...filters,
          ...(editing === 'new' ? [{ id: 'new' }] : []),
        ]"
        :key="filter.id"
      >
        <div
          v-if="editing === filter.id"
          class="flex flex-col gap-3 p-3 rounded-lg outline outline-1 outline-n-brand"
        >
          <div class="grid gap-3 sm:grid-cols-4">
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_AGENTS.FILTERS.MATCH') }}
              <select v-model="form.match_type" class="!mb-0">
                <option v-for="item in MATCH_TYPES" :key="item" :value="item">
                  {{ $t(`AI_AGENTS.FILTERS.MATCH_TYPES.${item}`) }}
                </option>
              </select>
            </label>
            <label
              v-if="!SHAPE_TYPES.includes(form.match_type)"
              class="flex flex-col gap-1 text-label-small text-n-slate-11"
            >
              {{ $t('AI_AGENTS.FILTERS.PATTERN') }}
              <input v-model="form.pattern" class="!mb-0" />
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_AGENTS.FILTERS.SCOPE') }}
              <select v-model="form.scope" class="!mb-0">
                <option v-for="item in SCOPES" :key="item" :value="item">
                  {{ $t(`AI_AGENTS.FILTERS.SCOPES.${item}`) }}
                </option>
              </select>
            </label>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_AGENTS.FILTERS.ACTION') }}
              <select v-model="form.filter_action" class="!mb-0">
                <option v-for="item in ACTIONS" :key="item" :value="item">
                  {{ $t(`AI_AGENTS.FILTERS.ACTIONS.${item}`) }}
                </option>
              </select>
            </label>
          </div>
          <label
            v-if="form.filter_action === 'reply'"
            class="flex flex-col gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('AI_AGENTS.FILTERS.REPLY') }}
            <input v-model="form.reply_text" class="!mb-0" />
          </label>
          <div class="grid gap-3 sm:grid-cols-2">
            <div class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_AGENTS.FILTERS.CHANNELS') }}
              <div class="flex flex-wrap gap-2">
                <label
                  v-for="channel in channels"
                  :key="channel.inbox_id"
                  class="flex items-center gap-1 text-n-slate-12"
                >
                  <input
                    v-model="form.inbox_ids"
                    type="checkbox"
                    :value="channel.inbox_id"
                  />
                  {{ channel.name }}
                </label>
              </div>
              <span>{{ $t('AI_AGENTS.FILTERS.CHANNELS_HINT') }}</span>
            </div>
            <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
              {{ $t('AI_AGENTS.FILTERS.PHONES') }}
              <input v-model="form.phones" class="!mb-0 font-mono" />
              <span>{{ $t('AI_AGENTS.FILTERS.PHONES_HINT') }}</span>
            </label>
          </div>
          <div class="flex gap-2">
            <Button
              :label="$t('AI_AGENTS.FILTERS.SAVE')"
              :is-loading="isSaving"
              xs
              @click="save"
            />
            <Button
              :label="$t('AI_AGENTS.FORM.CANCEL')"
              slate
              faded
              xs
              @click="editing = null"
            />
          </div>
        </div>

        <div
          v-else-if="filter.id !== 'new'"
          class="flex items-center gap-3 px-3 py-2 rounded-lg bg-n-alpha-1"
          :class="{ 'opacity-60': !filter.active }"
        >
          <span class="flex-1 text-body-main text-n-slate-12">
            {{
              $t('AI_AGENTS.FILTERS.SENTENCE', {
                match: $t(`AI_AGENTS.FILTERS.MATCH_TYPES.${filter.match_type}`),
                pattern: filter.pattern ? `"${filter.pattern}"` : '',
                scope: $t(`AI_AGENTS.FILTERS.SCOPES.${filter.scope}`),
                action: $t(`AI_AGENTS.FILTERS.ACTIONS.${filter.filter_action}`),
              })
            }}
            <span
              v-if="filter.inbox_ids.length || filter.phones.length"
              class="text-label-small text-n-slate-11"
            >
              ·
              {{
                [...filter.inbox_ids.map(channelName), ...filter.phones].join(
                  ', '
                )
              }}
            </span>
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ $t('AI_AGENTS.FILTERS.HITS', { count: filter.hits }) }}
          </span>
          <Switch
            :model-value="filter.active"
            @update:model-value="toggle(filter, $event)"
          />
          <Button icon="i-lucide-pencil" slate ghost xs @click="open(filter)" />
          <Button
            icon="i-lucide-trash-2"
            ruby
            ghost
            xs
            @click="remove(filter)"
          />
        </div>
      </template>
    </div>
  </Dialog>
</template>
