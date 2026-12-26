<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "Novo agente": start from scratch or from a ready-made template. A template asks the
// company's data first: the products it offers (off takes their parts out of the prompt and
// the base) with their names, and the other data (cities...). Left as they come, they keep the
// template's default. "Atualizar pelo modelo" opens it at the data, with what was typed then.
const emit = defineEmits(['blank', 'done']);

const { t } = useI18n();
const dialogRef = ref(null);
const templates = ref([]);
const template = ref(null);
const products = ref({});
const fields = ref({});
const isUpdate = ref(false);
// The agent's form ("Atualizar pelo modelo" / "Vincular a um modelo"): the template then comes
// back merged with its texts, section by section, instead of replacing them
const mergeWith = ref(null);
const isLoading = ref(false);

const title = computed(() => {
  if (!template.value) {
    return mergeWith.value
      ? t('AI_AGENTS.SETUP.LINK_TITLE')
      : t('AI_AGENTS.SETUP.TITLE');
  }
  return t('AI_AGENTS.SETUP.DATA_TITLE', { name: template.value.name });
});

const loadTemplates = async () => {
  if (templates.value.length) return;
  const { data } = await AiAgentsAPI.templates();
  templates.value = data.payload;
};

// A list keeps copies of its rows; an option is on or off; the rest is text
const fieldValue = (item, saved) => {
  if (item.type === 'list') {
    const rows = Array.isArray(saved) && saved.length ? saved : item.default;
    return rows.map(row => ({ ...row }));
  }
  if (item.type === 'option') {
    return saved === undefined ? Boolean(item.default) : saved !== '';
  }
  return saved || item.default;
};

// The fields by group, in the template's order; those of an option show under it
const groups = computed(() => {
  const list = [];
  (template.value?.fields || [])
    .filter(item => !item.parent)
    .forEach(item => {
      const name = item.group || t('AI_AGENTS.SETUP.FIELDS');
      let group = list.find(entry => entry.name === name);
      if (!group) {
        group = { name, fields: [] };
        list.push(group);
      }
      group.fields.push(item);
    });
  return list;
});

const childrenOf = item =>
  template.value.fields.filter(field => field.parent === item.key);

const addRow = item => {
  fields.value[item.key].push(
    Object.fromEntries(item.columns.map(column => [column.key, '']))
  );
};

const removeRow = (item, index) => {
  fields.value[item.key].splice(index, 1);
};

const typedField = item => {
  const value = fields.value[item.key];
  if (item.type === 'list') {
    const first = item.columns[0].key;
    return value.filter(row => String(row[first] || '').trim());
  }
  return value;
};

// What was typed for each product ({ on, name }) and field, or the template's defaults
const fill = (chosen, values = {}) => {
  template.value = chosen;
  products.value = Object.fromEntries(
    chosen.products.map(item => {
      const saved = values[item.key];
      const typed = saved !== undefined;
      return [
        item.key,
        {
          on: typed ? saved !== '' : true,
          name: typed && saved !== '' ? saved : item.default,
        },
      ];
    })
  );
  fields.value = Object.fromEntries(
    chosen.fields.map(item => [item.key, fieldValue(item, values[item.key])])
  );
};

const open = async () => {
  isUpdate.value = false;
  mergeWith.value = null;
  template.value = null;
  dialogRef.value?.open();
  try {
    await loadTemplates();
  } catch (error) {
    useAlert(t('AI_AGENTS.ERROR'));
  }
};

const openForUpdate = async agent => {
  isUpdate.value = true;
  mergeWith.value = agent;
  try {
    await loadTemplates();
    const chosen = templates.value.find(
      item => item.key === agent.template_key
    );
    if (!chosen) {
      useAlert(t('AI_AGENTS.SETUP.TEMPLATE_GONE'));
      return;
    }
    fill(chosen, agent.template_values || {});
    dialogRef.value?.open();
  } catch (error) {
    useAlert(t('AI_AGENTS.ERROR'));
  }
};

// An agent made before templates: pick its template and type the company's data once
const openForLink = async agent => {
  isUpdate.value = true;
  mergeWith.value = agent;
  template.value = null;
  dialogRef.value?.open();
  try {
    await loadTemplates();
  } catch (error) {
    useAlert(t('AI_AGENTS.ERROR'));
  }
};

const startBlank = () => {
  dialogRef.value?.close();
  emit('blank');
};

// A product that only makes sense with another one (the partner TV app needs the TV service)
const blocked = item =>
  Boolean(item.requires) && !products.value[item.requires]?.on;

const values = () => ({
  ...Object.fromEntries(
    template.value.products.map(item => [
      item.key,
      products.value[item.key].on && !blocked(item)
        ? products.value[item.key].name.trim() || item.default
        : false,
    ])
  ),
  ...Object.fromEntries(
    template.value.fields.map(item => [item.key, typedField(item)])
  ),
});

const confirm = async () => {
  isLoading.value = true;
  try {
    const agent = mergeWith.value;
    const { data } = agent
      ? await AiAgentsAPI.templateMerge({
          id: agent.id,
          key: template.value.key,
          values: values(),
          current: {
            prompt: agent.prompt,
            internal_base: agent.internal_base,
            handoff_description: agent.handoff_description,
            tools: agent.tools,
          },
        })
      : await AiAgentsAPI.renderTemplate(template.value.key, values());
    dialogRef.value?.close();
    emit('done', data, isUpdate.value);
  } catch (error) {
    useAlert(t('AI_AGENTS.ERROR'));
  } finally {
    isLoading.value = false;
  }
};

defineExpose({ open, openForUpdate, openForLink });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="2xl"
    overflow-y-auto
    :title="title"
    :description="template ? $t('AI_AGENTS.SETUP.DATA_HELP') : ''"
    :show-confirm-button="Boolean(template)"
    :confirm-button-label="
      isUpdate ? $t('AI_AGENTS.SETUP.APPLY') : $t('AI_AGENTS.SETUP.CREATE')
    "
    :is-loading="isLoading"
    @confirm="confirm"
  >
    <div v-if="!template" class="grid gap-3 sm:grid-cols-2">
      <button
        v-if="!mergeWith"
        type="button"
        class="flex flex-col gap-1 p-4 text-start rounded-xl outline outline-1 outline-n-weak hover:bg-n-alpha-1"
        @click="startBlank"
      >
        <span class="flex items-center gap-2 text-heading-3 text-n-slate-12">
          <span class="i-lucide-file-plus size-4" />
          {{ $t('AI_AGENTS.SETUP.BLANK') }}
        </span>
        <span class="text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.SETUP.BLANK_HELP') }}
        </span>
      </button>
      <button
        v-for="item in templates"
        :key="item.key"
        type="button"
        class="flex flex-col gap-1 p-4 text-start rounded-xl outline outline-1 outline-n-weak hover:bg-n-alpha-1"
        @click="fill(item)"
      >
        <span class="flex items-center gap-2 text-heading-3 text-n-slate-12">
          <span class="i-lucide-library size-4" />
          {{ $t('AI_AGENTS.SETUP.FROM_TEMPLATE', { name: item.name }) }}
          <code
            class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
          >
            {{ item.role }}
          </code>
        </span>
        <span class="text-label-small text-n-slate-11">
          {{ item.description }}
        </span>
      </button>
    </div>

    <div v-else class="flex flex-col gap-5">
      <section v-if="template.products.length" class="flex flex-col gap-2">
        <h3 class="text-heading-3 text-n-slate-12">
          {{ $t('AI_AGENTS.SETUP.PRODUCTS') }}
        </h3>
        <div
          v-for="item in template.products"
          :key="item.key"
          class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1"
          :class="{ 'opacity-60': blocked(item) }"
        >
          <div class="flex items-center justify-between gap-3">
            <span class="flex flex-col">
              <span class="text-body-main text-n-slate-12">
                {{ item.label }}
              </span>
              <span class="text-label-small text-n-slate-11">
                {{ item.help }}
              </span>
            </span>
            <Switch v-model="products[item.key].on" :disabled="blocked(item)" />
          </div>
          <input
            v-if="products[item.key].on && !blocked(item)"
            v-model="products[item.key].name"
            type="text"
            class="!mb-0"
            :placeholder="item.default"
            :aria-label="item.label"
          />
        </div>
      </section>

      <section
        v-for="group in groups"
        :key="group.name"
        class="flex flex-col gap-3"
      >
        <h3 class="text-heading-3 text-n-slate-12">{{ group.name }}</h3>
        <div
          v-for="item in group.fields"
          :key="item.key"
          class="flex flex-col gap-1 text-label-small text-n-slate-11"
        >
          <div
            v-if="item.type === 'option'"
            class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1"
          >
            <div class="flex items-center justify-between gap-3">
              <span class="flex flex-col">
                <span class="text-body-main text-n-slate-12">
                  {{ item.label }}
                </span>
                <span>{{ item.help }}</span>
              </span>
              <Switch v-model="fields[item.key]" />
            </div>
            <template v-if="fields[item.key]">
              <label
                v-for="child in childrenOf(item)"
                :key="child.key"
                class="flex flex-col gap-1"
              >
                {{ child.label }}
                <input
                  v-model="fields[child.key]"
                  type="text"
                  class="!mb-0"
                  :placeholder="child.default"
                />
                <span v-if="child.help">{{ child.help }}</span>
              </label>
            </template>
          </div>
          <template v-else-if="item.type === 'list'">
            <span>{{ item.label }}</span>
            <div
              v-for="(row, index) in fields[item.key]"
              :key="index"
              class="flex items-center gap-2"
            >
              <input
                v-for="(column, position) in item.columns"
                :key="column.key"
                v-model="row[column.key]"
                type="text"
                class="!mb-0 min-w-0"
                :class="position === 0 ? 'flex-[2]' : 'flex-1'"
                :placeholder="column.label"
                :aria-label="column.label"
              />
              <Button
                icon="i-lucide-trash-2"
                slate
                ghost
                xs
                :aria-label="$t('AI_AGENTS.SETUP.REMOVE_ROW')"
                @click="removeRow(item, index)"
              />
            </div>
            <div>
              <Button
                :label="$t('AI_AGENTS.SETUP.ADD_ROW')"
                icon="i-lucide-plus"
                slate
                link
                xs
                @click="addRow(item)"
              />
            </div>
            <span>{{ item.help }}</span>
          </template>
          <label v-else class="flex flex-col gap-1">
            {{ item.label }}
            <textarea
              v-if="item.type === 'textarea'"
              v-model="fields[item.key]"
              rows="3"
              class="!mb-0"
              :placeholder="item.default"
            />
            <input
              v-else
              v-model="fields[item.key]"
              type="text"
              class="!mb-0"
              :placeholder="item.default"
            />
            <span v-if="item.help">{{ item.help }}</span>
          </label>
        </div>
      </section>

      <p class="text-label-small text-n-slate-11">
        {{
          isUpdate
            ? $t('AI_AGENTS.SETUP.UPDATE_NOTE')
            : $t('AI_AGENTS.SETUP.CREATE_NOTE')
        }}
      </p>
      <div v-if="!isUpdate || !mergeWith?.template_key">
        <Button
          :label="$t('AI_AGENTS.SETUP.BACK')"
          icon="i-lucide-arrow-left"
          slate
          link
          xs
          @click="template = null"
        />
      </div>
    </div>
  </Dialog>
</template>
