<script setup>
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import KzSignatureTemplatesAPI from 'dashboard/api/kzSignatureTemplates';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import KzSignatureOptions from 'dashboard/components-next/zapsign/KzSignatureOptions.vue';

// The contract models of the KzSign: add one (name + .docx), and for each its
// fixed values (picked from the variables the .docx has), what the customer goes through to
// sign (codes, location, ways to sign), whether it is in use, replacing the file or removing it.
// The kinds of term the AI agents' gerar_contrato generates (one model each)
const AI_GROUPS = ['scm', 'combo', 'movel'];
const { t } = useI18n();

const templates = ref([]);
const openId = ref(null);
const isSaving = ref(false);
const newName = ref('');
const newFile = ref(null);
const fileInput = ref(null);
const pickedVariable = ref({});

const errorOf = error =>
  error?.response?.data?.error ||
  error?.response?.data?.message ||
  t('KZ_SIGNATURE.TEMPLATES.ERROR');

const load = async () => {
  const { data } = await KzSignatureTemplatesAPI.get();
  templates.value = data.payload;
};

const replaceTemplate = updated => {
  templates.value = templates.value.map(item =>
    item.id === updated.id ? updated : item
  );
};

const create = async () => {
  isSaving.value = true;
  try {
    const { data } = await KzSignatureTemplatesAPI.createTemplate({
      name: newName.value.trim(),
      file: newFile.value,
    });
    templates.value = [...templates.value, data];
    openId.value = data.id;
    newName.value = '';
    newFile.value = null;
    fileInput.value.value = '';
    useAlert(t('KZ_SIGNATURE.TEMPLATES.CREATED'));
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSaving.value = false;
  }
};

const save = async (template, values) => {
  isSaving.value = true;
  try {
    const { data } = await KzSignatureTemplatesAPI.updateTemplate(
      template.id,
      values
    );
    // A kind of term the AI uses goes to one model only: the one that had it loses it
    if (data.ai_group)
      templates.value.forEach(item => {
        if (item.id !== data.id && item.ai_group === data.ai_group)
          item.ai_group = null;
      });
    replaceTemplate(data);
    useAlert(t('KZ_SIGNATURE.TEMPLATES.SAVED'));
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSaving.value = false;
  }
};

const remove = async template => {
  try {
    await KzSignatureTemplatesAPI.delete(template.id);
    templates.value = templates.value.filter(item => item.id !== template.id);
  } catch (error) {
    useAlert(errorOf(error));
  }
};

const freeVariables = template =>
  template.variables.filter(
    variable => !(`{{${variable}}}` in template.fixed_values)
  );

const addFixed = template => {
  const variable = pickedVariable.value[template.id];
  if (!variable) return;
  template.fixed_values = { ...template.fixed_values, [`{{${variable}}}`]: '' };
  pickedVariable.value[template.id] = undefined;
};

const removeFixed = (template, variable) => {
  const { [variable]: _removed, ...rest } = template.fixed_values;
  template.fixed_values = rest;
};

const replaceFile = (template, event) => {
  const [file] = event.target.files;
  if (file) save(template, { file });
};

onMounted(load);
</script>

<template>
  <div class="flex flex-col gap-3">
    <div
      v-for="template in templates"
      :key="template.id"
      class="flex flex-col gap-3 p-3 rounded-lg bg-n-alpha-1"
    >
      <div class="flex items-center gap-3">
        <button
          type="button"
          class="flex flex-col flex-1 min-w-0 text-start"
          @click="openId = openId === template.id ? null : template.id"
        >
          <span class="text-body-main text-n-slate-12">{{
            template.name
          }}</span>
          <span class="truncate text-label-small text-n-slate-11">
            {{
              $t('KZ_SIGNATURE.TEMPLATES.SUMMARY', {
                file: template.file_name,
                count: template.variables.length,
              })
            }}
          </span>
          <span
            v-if="template.ai_group"
            class="flex items-center gap-1 mt-1 text-label-small text-n-iris-11"
          >
            <span class="i-lucide-sparkles size-3.5" />
            <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
            {{ $t(`KZ_SIGNATURE.TEMPLATES.AI_GROUPS.${template.ai_group}`) }}
          </span>
        </button>
        <Switch
          :model-value="template.active"
          :disabled="isSaving"
          @update:model-value="save(template, { active: $event })"
        />
      </div>

      <template v-if="openId === template.id">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          <span class="flex items-center gap-1">
            {{ $t('KZ_SIGNATURE.TEMPLATES.AI_GROUP') }}
            <HelpTip
              :title="$t('KZ_SIGNATURE.TEMPLATES.AI_GROUP')"
              :text="$t('KZ_SIGNATURE.TEMPLATES.AI_GROUP_HELP')"
            />
          </span>
          <select
            :value="template.ai_group || ''"
            class="!mb-0"
            :disabled="isSaving"
            @change="save(template, { aiGroup: $event.target.value })"
          >
            <option value="">{{ $t('KZ_SIGNATURE.TEMPLATES.AI_NONE') }}</option>
            <option v-for="group in AI_GROUPS" :key="group" :value="group">
              <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
              {{ $t(`KZ_SIGNATURE.TEMPLATES.AI_GROUPS.${group}`) }}
            </option>
          </select>
        </label>
        <div class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-2">
          <span class="text-label text-n-slate-12">
            {{ $t('KZ_SIGNATURE.OPTIONS.TITLE') }}
          </span>
          <KzSignatureOptions
            :model-value="template.options"
            :disabled="isSaving"
            @update:model-value="save(template, { options: $event })"
          />
        </div>

        <span class="text-label-small text-n-slate-11">
          {{ $t('KZ_SIGNATURE.TEMPLATES.FIXED') }}
        </span>
        <div
          v-for="(value, variable) in template.fixed_values"
          :key="variable"
          class="flex items-center gap-2"
        >
          <code class="w-2/5 truncate text-label-small text-n-slate-12">
            {{ variable }}
          </code>
          <input
            v-model="template.fixed_values[variable]"
            type="text"
            class="flex-1 !mb-0"
          />
          <Button
            icon="i-lucide-x"
            slate
            ghost
            xs
            :title="$t('KZ_SIGNATURE.TEMPLATES.REMOVE_FIXED')"
            @click="removeFixed(template, variable)"
          />
        </div>
        <div v-if="freeVariables(template).length" class="flex gap-2">
          <select v-model="pickedVariable[template.id]" class="flex-1 !mb-0">
            <option :value="undefined" disabled>
              {{ $t('KZ_SIGNATURE.TEMPLATES.ADD_FIXED') }}
            </option>
            <option
              v-for="variable in freeVariables(template)"
              :key="variable"
              :value="variable"
            >
              {{ variable }}
            </option>
          </select>
          <Button
            :label="$t('KZ_SIGNATURE.TEMPLATES.ADD')"
            icon="i-lucide-plus"
            slate
            faded
            xs
            :disabled="!pickedVariable[template.id]"
            @click="addFixed(template)"
          />
        </div>

        <div class="flex flex-wrap items-center gap-2">
          <Button
            :label="$t('KZ_SIGNATURE.TEMPLATES.SAVE')"
            :is-loading="isSaving"
            sm
            @click="
              save(template, {
                name: template.name,
                fixedValues: template.fixed_values,
              })
            "
          />
          <label
            class="px-3 py-1.5 rounded-lg cursor-pointer text-label-small bg-n-alpha-2 text-n-slate-12"
          >
            {{ $t('KZ_SIGNATURE.TEMPLATES.REPLACE_FILE') }}
            <input
              type="file"
              accept=".docx"
              class="hidden"
              @change="replaceFile(template, $event)"
            />
          </label>
          <Button
            :label="$t('KZ_SIGNATURE.TEMPLATES.DELETE')"
            ruby
            ghost
            sm
            @click="remove(template)"
          />
        </div>
      </template>
    </div>

    <div
      class="flex flex-col gap-2 p-3 rounded-lg outline outline-1 outline-n-weak"
    >
      <span class="text-label text-n-slate-12">
        {{ $t('KZ_SIGNATURE.TEMPLATES.NEW') }}
      </span>
      <input
        v-model="newName"
        type="text"
        class="!mb-0"
        :placeholder="$t('KZ_SIGNATURE.TEMPLATES.NAME')"
      />
      <input
        ref="fileInput"
        type="file"
        accept=".docx"
        class="!mb-0 text-label-small"
        @change="newFile = $event.target.files[0] || null"
      />
      <span class="text-label-small text-n-slate-11">
        {{ $t('KZ_SIGNATURE.TEMPLATES.FILE_HINT') }}
      </span>
      <div>
        <Button
          :label="$t('KZ_SIGNATURE.TEMPLATES.CREATE')"
          icon="i-lucide-plus"
          sm
          :is-loading="isSaving"
          :disabled="!newName.trim() || !newFile"
          @click="create"
        />
      </div>
    </div>
  </div>
</template>
