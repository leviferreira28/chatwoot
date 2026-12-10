<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import {
  INTERACTIVE_TYPES,
  MAX_BUTTONS,
  MAX_LIST_ITEMS,
  BUTTON_TITLE_LENGTH,
  LIST_TITLE_LENGTH,
  isInteractiveReady,
  buildInteractivePayload,
} from './interactiveMessage';

// Buttons, list, link button, location and location request. The official API sends the
// real interactive message; QR code sessions send the same content as text.
const { t } = useI18n();

const dialogRef = ref(null);
const conversationId = ref(null);
const type = ref('buttons');
const form = ref({});
const isSaving = ref(false);

const emptyForm = () => ({
  body: '',
  options: [{ title: '', description: '' }],
  label: '',
  url: '',
  latitude: '',
  longitude: '',
  name: '',
  address: '',
});

const typeLabels = computed(() => ({
  buttons: t('CONVERSATION_TOOLS.INTERACTIVE.TYPES.BUTTONS'),
  list: t('CONVERSATION_TOOLS.INTERACTIVE.TYPES.LIST'),
  cta_url: t('CONVERSATION_TOOLS.INTERACTIVE.TYPES.CTA_URL'),
  location: t('CONVERSATION_TOOLS.INTERACTIVE.TYPES.LOCATION'),
  location_request: t('CONVERSATION_TOOLS.INTERACTIVE.TYPES.LOCATION_REQUEST'),
}));
const hasOptions = computed(() => ['buttons', 'list'].includes(type.value));
const maxOptions = computed(() =>
  type.value === 'buttons' ? MAX_BUTTONS : MAX_LIST_ITEMS
);
const titleLength = computed(() =>
  type.value === 'buttons' ? BUTTON_TITLE_LENGTH : LIST_TITLE_LENGTH
);
const isReady = computed(() => isInteractiveReady(type.value, form.value));

const open = chat => {
  conversationId.value = chat.id;
  type.value = 'buttons';
  form.value = emptyForm();
  dialogRef.value.open();
};

const addOption = () => {
  form.value.options.push({ title: '', description: '' });
};
const removeOption = index => {
  form.value.options.splice(index, 1);
};
const changeType = value => {
  type.value = value;
  form.value.options = form.value.options.slice(0, maxOptions.value);
};

const send = async () => {
  isSaving.value = true;
  try {
    await ConversationToolsAPI.sendInteractive(
      conversationId.value,
      buildInteractivePayload(type.value, form.value)
    );
    dialogRef.value.close();
  } catch (error) {
    useAlert(t('CONVERSATION_TOOLS.INTERACTIVE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.INTERACTIVE.TITLE')"
    :description="$t('CONVERSATION_TOOLS.INTERACTIVE.DESCRIPTION')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.INTERACTIVE.SEND')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="lg"
    @confirm="send"
  >
    <div class="flex flex-col gap-3">
      <div class="flex flex-wrap gap-1">
        <button
          v-for="option in INTERACTIVE_TYPES"
          :key="option"
          type="button"
          class="px-2.5 py-1 rounded-lg text-label-small outline outline-1"
          :class="
            type === option
              ? 'bg-n-brand/10 text-n-brand outline-n-brand'
              : 'text-n-slate-11 outline-n-weak hover:bg-n-alpha-1'
          "
          @click="changeType(option)"
        >
          {{ typeLabels[option] }}
        </button>
      </div>

      <textarea
        v-if="type !== 'location'"
        v-model="form.body"
        rows="3"
        maxlength="1024"
        class="!mb-0"
        :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.BODY')"
      />

      <template v-if="hasOptions">
        <div
          v-for="(option, index) in form.options"
          :key="index"
          class="flex items-start gap-2"
        >
          <div class="flex flex-col flex-1 gap-1">
            <input
              v-model="option.title"
              :maxlength="titleLength"
              class="!mb-0"
              :placeholder="
                $t('CONVERSATION_TOOLS.INTERACTIVE.OPTION', {
                  number: index + 1,
                })
              "
            />
            <input
              v-if="type === 'list'"
              v-model="option.description"
              maxlength="72"
              class="!mb-0"
              :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.OPTION_HINT')"
            />
          </div>
          <Button
            v-if="form.options.length > 1"
            size="sm"
            variant="ghost"
            color="slate"
            icon="i-lucide-x"
            @click="removeOption(index)"
          />
        </div>
        <div>
          <Button
            v-if="form.options.length < maxOptions"
            size="sm"
            variant="outline"
            icon="i-lucide-plus"
            :label="$t('CONVERSATION_TOOLS.INTERACTIVE.ADD_OPTION')"
            @click="addOption"
          />
        </div>
      </template>

      <template v-if="type === 'cta_url'">
        <input
          v-model="form.label"
          maxlength="20"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.LABEL')"
        />
        <input
          v-model="form.url"
          type="url"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.URL')"
        />
      </template>

      <template v-if="type === 'location'">
        <div class="grid grid-cols-2 gap-2">
          <input
            v-model="form.latitude"
            type="number"
            step="any"
            class="!mb-0"
            :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.LATITUDE')"
          />
          <input
            v-model="form.longitude"
            type="number"
            step="any"
            class="!mb-0"
            :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.LONGITUDE')"
          />
        </div>
        <input
          v-model="form.name"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.PLACE_NAME')"
        />
        <input
          v-model="form.address"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.INTERACTIVE.ADDRESS')"
        />
      </template>
    </div>
  </Dialog>
</template>
