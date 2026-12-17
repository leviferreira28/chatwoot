<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import TemplateSubmissionsAPI from 'dashboard/api/templateSubmissions';
import {
  BUTTON_TYPES,
  HEADER_FILE_TYPES,
  HEADER_FORMATS,
  LIMITS,
  TEMPLATE_CATEGORIES,
  emptyButton,
  emptyTemplateForm,
  fillExamples,
  formFrom,
  nextVariable,
  templateName,
  variablesOf,
} from 'dashboard/helper/templateForm';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Criar modelo": the administrator writes a WhatsApp template (or asks the AI for a draft,
// and to correct one Meta rejected), sees how the customer will read it and sends it to Meta
// for approval. Meta's rules are checked again by the server before sending.
const emit = defineEmits(['submitted']);

const { t } = useI18n();
const inboxes = useMapGetter('inboxes/getInboxes');

const dialogRef = ref(null);
const form = ref(emptyTemplateForm());
const inboxId = ref(null);
const headerFile = ref(null);
const description = ref('');
const aiNotes = ref('');
const rejectedReason = ref('');
const isWriting = ref(false);
const isSubmitting = ref(false);

// Only official WhatsApp (Cloud API) channels have templates
const cloudInboxes = computed(() =>
  inboxes.value.filter(inbox => inbox.provider === 'whatsapp_cloud')
);

const bodyVariables = computed(() => variablesOf(form.value.body));
const headerHasVariable = computed(
  () => variablesOf(form.value.header_text).length > 0
);
const isMediaHeader = computed(() =>
  ['IMAGE', 'VIDEO', 'DOCUMENT'].includes(form.value.header_format)
);

// One example field per body variable
watch(bodyVariables, numbers => {
  const examples = [...form.value.body_examples];
  examples.length = numbers.length;
  form.value.body_examples = Array.from(examples, item => item || '');
});

const canSubmit = computed(
  () =>
    inboxId.value &&
    form.value.name &&
    form.value.body.trim() &&
    (!isMediaHeader.value || headerFile.value)
);

const open = ({ draft = null, inbox = null, reason = '' } = {}) => {
  form.value = draft ? formFrom(draft) : emptyTemplateForm();
  inboxId.value = inbox || cloudInboxes.value[0]?.id || null;
  rejectedReason.value = reason;
  description.value = '';
  aiNotes.value = '';
  headerFile.value = null;
  dialogRef.value.open();
};

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('TEMPLATE_EDITOR.ERROR');

const writeWithAi = async () => {
  isWriting.value = true;
  try {
    const hasDraft = Boolean(form.value.body.trim());
    const { data } = await TemplateSubmissionsAPI.draft({
      description: description.value || form.value.name,
      draft: hasDraft ? form.value : null,
      rejectedReason: rejectedReason.value,
    });
    aiNotes.value = data.notes || '';
    form.value = formFrom({ ...form.value, ...data });
    rejectedReason.value = '';
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isWriting.value = false;
  }
};

const insertVariable = () => {
  form.value.body = `${form.value.body}${nextVariable(form.value.body)}`;
};

const addButton = type => {
  form.value.buttons.push(emptyButton(type));
};

const removeButton = index => {
  form.value.buttons.splice(index, 1);
};

const onHeaderFile = event => {
  [headerFile.value] = event.target.files;
};

const submit = async () => {
  isSubmitting.value = true;
  try {
    await TemplateSubmissionsAPI.submit({
      inboxId: inboxId.value,
      form: { ...form.value, name: templateName(form.value.name) },
      headerFile: isMediaHeader.value ? headerFile.value : null,
    });
    useAlert(t('TEMPLATE_EDITOR.SUBMITTED'));
    dialogRef.value.close();
    emit('submitted');
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSubmitting.value = false;
  }
};

// Enter in a field must not send the template to Meta
const keepEnter = event => {
  if (event.target.tagName !== 'TEXTAREA') event.preventDefault();
};

// Preview, as the customer reads it
const previewHeader = computed(() =>
  fillExamples(form.value.header_text, [form.value.header_example])
);
const previewBody = computed(() =>
  fillExamples(form.value.body, form.value.body_examples)
);
const BUTTON_ICONS = {
  QUICK_REPLY: 'i-lucide-reply',
  URL: 'i-lucide-external-link',
  PHONE_NUMBER: 'i-lucide-phone',
  COPY_CODE: 'i-lucide-copy',
};
const MEDIA_ICONS = {
  IMAGE: 'i-lucide-image',
  VIDEO: 'i-lucide-video',
  DOCUMENT: 'i-lucide-file-text',
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('TEMPLATE_EDITOR.TITLE')"
    :confirm-button-label="$t('TEMPLATE_EDITOR.SUBMIT')"
    :is-loading="isSubmitting"
    :disable-confirm-button="!canSubmit"
    width="5xl"
    overflow-y-auto
    @confirm="submit"
  >
    <div
      class="grid grid-cols-1 lg:grid-cols-[1fr_20rem] gap-6"
      @keydown.enter="keepEnter"
    >
      <div class="flex flex-col gap-4 min-w-0">
        <div
          class="flex flex-col gap-2 p-3 rounded-xl bg-n-iris-2 outline outline-1 -outline-offset-1 outline-n-iris-5"
        >
          <span class="flex items-center gap-1.5 text-label text-n-iris-12">
            <span class="i-lucide-sparkles size-4" />
            {{ $t('TEMPLATE_EDITOR.AI.TITLE') }}
            <HelpTip
              class="ms-auto"
              :title="$t('TEMPLATE_EDITOR.AI.TITLE')"
              :text="$t('TEMPLATE_EDITOR.AI.HELP')"
            />
          </span>
          <p
            v-if="rejectedReason"
            class="m-0 px-2 py-1.5 rounded-lg bg-n-ruby-3 text-label-small text-n-ruby-11"
          >
            {{ $t('TEMPLATE_EDITOR.AI.REJECTED', { reason: rejectedReason }) }}
          </p>
          <textarea
            v-model="description"
            rows="2"
            class="!mb-0"
            :placeholder="$t('TEMPLATE_EDITOR.AI.PLACEHOLDER')"
          />
          <div class="flex items-center gap-2">
            <Button
              type="button"
              :label="
                rejectedReason
                  ? $t('TEMPLATE_EDITOR.AI.FIX')
                  : $t('TEMPLATE_EDITOR.AI.WRITE')
              "
              icon="i-lucide-wand-sparkles"
              :is-loading="isWriting"
              :disabled="!description.trim() && !form.body.trim()"
              sm
              @click="writeWithAi"
            />
            <span v-if="aiNotes" class="text-label-small text-n-slate-11">
              {{ aiNotes }}
            </span>
          </div>
        </div>

        <div class="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEMPLATE_EDITOR.INBOX') }}
            <select v-model="inboxId" class="!mb-0">
              <option
                v-for="inbox in cloudInboxes"
                :key="inbox.id"
                :value="inbox.id"
              >
                {{ inbox.name }}
              </option>
            </select>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEMPLATE_EDITOR.NAME') }}
            <input
              v-model="form.name"
              type="text"
              class="!mb-0 font-mono"
              :placeholder="$t('TEMPLATE_EDITOR.NAME_PLACEHOLDER')"
              @blur="form.name = templateName(form.name)"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEMPLATE_EDITOR.CATEGORY') }}
            <select v-model="form.category" class="!mb-0">
              <option
                v-for="category in TEMPLATE_CATEGORIES"
                :key="category"
                :value="category"
              >
                {{ $t(`TEMPLATE_EDITOR.CATEGORIES.${category}`) }}
              </option>
            </select>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEMPLATE_EDITOR.LANGUAGE') }}
            <input
              v-model="form.language"
              type="text"
              class="!mb-0 font-mono"
            />
          </label>
        </div>
        <p class="m-0 text-label-small text-n-slate-10">
          {{ $t(`TEMPLATE_EDITOR.CATEGORY_HELP.${form.category}`) }}
        </p>

        <div class="flex flex-col gap-2">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('TEMPLATE_EDITOR.HEADER') }}
            <select v-model="form.header_format" class="!mb-0">
              <option
                v-for="format in HEADER_FORMATS"
                :key="format"
                :value="format"
              >
                {{ $t(`TEMPLATE_EDITOR.HEADER_FORMATS.${format}`) }}
              </option>
            </select>
          </label>
          <template v-if="form.header_format === 'TEXT'">
            <input
              v-model="form.header_text"
              type="text"
              class="!mb-0"
              :maxlength="LIMITS.header"
              :placeholder="$t('TEMPLATE_EDITOR.HEADER_TEXT')"
            />
            <input
              v-if="headerHasVariable"
              v-model="form.header_example"
              type="text"
              class="!mb-0"
              :placeholder="$t('TEMPLATE_EDITOR.EXAMPLE_FOR', { n: 1 })"
            />
          </template>
          <label
            v-else-if="isMediaHeader"
            class="flex flex-col gap-1 text-label-small text-n-slate-11"
          >
            <input
              type="file"
              class="!mb-0"
              :accept="HEADER_FILE_TYPES[form.header_format]"
              @change="onHeaderFile"
            />
            {{ $t('TEMPLATE_EDITOR.HEADER_FILE_HELP') }}
          </label>
        </div>

        <div class="flex flex-col gap-2">
          <span
            class="flex items-center justify-between text-label-small text-n-slate-11"
          >
            {{ $t('TEMPLATE_EDITOR.BODY') }}
            <span class="flex items-center gap-2">
              <span class="tabular-nums">
                {{ form.body.length }}/{{ LIMITS.body }}
              </span>
              <Button
                type="button"
                :label="$t('TEMPLATE_EDITOR.ADD_VARIABLE')"
                icon="i-lucide-braces"
                slate
                faded
                xs
                @click="insertVariable"
              />
            </span>
          </span>
          <textarea
            v-model="form.body"
            rows="6"
            class="!mb-0"
            :maxlength="LIMITS.body"
            :placeholder="$t('TEMPLATE_EDITOR.BODY_PLACEHOLDER')"
          />
          <div
            v-if="bodyVariables.length"
            class="grid grid-cols-1 sm:grid-cols-2 gap-2"
          >
            <input
              v-for="(number, index) in bodyVariables"
              :key="number"
              v-model="form.body_examples[index]"
              type="text"
              class="!mb-0"
              :placeholder="$t('TEMPLATE_EDITOR.EXAMPLE_FOR', { n: number })"
            />
          </div>
          <p
            v-if="bodyVariables.length"
            class="m-0 text-label-small text-n-slate-10"
          >
            {{ $t('TEMPLATE_EDITOR.VARIABLES_HELP') }}
          </p>
        </div>

        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('TEMPLATE_EDITOR.FOOTER') }}
          <input
            v-model="form.footer"
            type="text"
            class="!mb-0"
            :maxlength="LIMITS.footer"
          />
        </label>

        <div class="flex flex-col gap-2">
          <span class="text-label-small text-n-slate-11">
            {{ $t('TEMPLATE_EDITOR.BUTTONS') }}
          </span>
          <div
            v-for="(button, index) in form.buttons"
            :key="index"
            class="flex flex-wrap items-center gap-2 p-2 rounded-lg bg-n-alpha-1 outline outline-1 -outline-offset-1 outline-n-weak"
          >
            <span
              class="size-4 shrink-0 text-n-slate-11"
              :class="BUTTON_ICONS[button.type]"
            />
            <input
              v-if="button.type !== 'COPY_CODE'"
              v-model="button.text"
              type="text"
              class="!mb-0 flex-1 min-w-[8rem]"
              :maxlength="LIMITS.button"
              :placeholder="$t('TEMPLATE_EDITOR.BUTTON_TEXT')"
            />
            <input
              v-if="button.type === 'URL'"
              v-model="button.url"
              type="url"
              class="!mb-0 flex-1 min-w-[12rem]"
              :placeholder="$t('TEMPLATE_EDITOR.URL_PLACEHOLDER')"
            />
            <input
              v-if="button.type === 'URL' && button.url.includes('{{')"
              v-model="button.url_example"
              type="url"
              class="!mb-0 flex-1 min-w-[12rem]"
              :placeholder="$t('TEMPLATE_EDITOR.URL_EXAMPLE')"
            />
            <input
              v-if="button.type === 'PHONE_NUMBER'"
              v-model="button.phone_number"
              type="tel"
              class="!mb-0 flex-1 min-w-[10rem]"
              :placeholder="$t('TEMPLATE_EDITOR.PHONE_PLACEHOLDER')"
            />
            <input
              v-if="button.type === 'COPY_CODE'"
              v-model="button.code"
              type="text"
              class="!mb-0 flex-1 min-w-[8rem]"
              maxlength="15"
              :placeholder="$t('TEMPLATE_EDITOR.CODE_EXAMPLE')"
            />
            <Button
              type="button"
              icon="i-lucide-trash-2"
              ruby
              ghost
              xs
              @click="removeButton(index)"
            />
          </div>
          <div class="flex flex-wrap gap-2">
            <Button
              v-for="type in BUTTON_TYPES"
              :key="type"
              type="button"
              :label="$t(`TEMPLATE_EDITOR.BUTTON_TYPES.${type}`)"
              :icon="BUTTON_ICONS[type]"
              slate
              faded
              xs
              @click="addButton(type)"
            />
          </div>
        </div>
      </div>

      <div class="flex flex-col gap-2">
        <span class="text-label-small text-n-slate-11">
          {{ $t('TEMPLATE_EDITOR.PREVIEW') }}
        </span>
        <div class="p-3 rounded-xl bg-n-teal-2 min-h-[12rem]">
          <div
            class="flex flex-col gap-1.5 p-2.5 rounded-lg rounded-ss-sm bg-n-solid-1 shadow-sm text-body-main text-n-slate-12"
          >
            <div
              v-if="isMediaHeader"
              class="grid place-content-center h-28 rounded-md bg-n-alpha-2 text-n-slate-10"
            >
              <span class="size-8" :class="MEDIA_ICONS[form.header_format]" />
            </div>
            <strong v-else-if="form.header_format === 'TEXT'">
              {{ previewHeader }}
            </strong>
            <span class="whitespace-pre-wrap break-words">
              {{ previewBody || $t('TEMPLATE_EDITOR.PREVIEW_EMPTY') }}
            </span>
            <span v-if="form.footer" class="text-label-small text-n-slate-10">
              {{ form.footer }}
            </span>
          </div>
          <div class="flex flex-col gap-1 mt-1">
            <span
              v-for="(button, index) in form.buttons"
              :key="index"
              class="flex items-center justify-center gap-1.5 py-1.5 rounded-lg bg-n-solid-1 shadow-sm text-label-small text-n-blue-11"
            >
              <span class="size-3.5" :class="BUTTON_ICONS[button.type]" />
              {{
                button.type === 'COPY_CODE'
                  ? $t('TEMPLATE_EDITOR.COPY_CODE_LABEL')
                  : button.text || $t('TEMPLATE_EDITOR.BUTTON_TEXT')
              }}
            </span>
          </div>
        </div>
        <p class="m-0 text-label-small text-n-slate-10">
          {{ $t('TEMPLATE_EDITOR.REVIEW_NOTE') }}
        </p>
      </div>
    </div>
  </Dialog>
</template>
