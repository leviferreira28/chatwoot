<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import ZapsignAPI from 'dashboard/api/zapsign';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Contratos" of the conversation's contact (ZapSign): where each one stands and sending a
// new one from a model, with its fields filled from what KzChat knows, to check before sending
const props = defineProps({
  conversationId: { type: Number, required: true },
});

const { t } = useI18n();

const STATUS_STYLES = {
  pending: 'bg-n-amber-3 text-n-amber-11',
  signed: 'bg-n-teal-3 text-n-teal-11',
  refused: 'bg-n-ruby-3 text-n-ruby-11',
  deleted: 'bg-n-alpha-2 text-n-slate-11',
};

const documents = ref([]);
const isLoading = ref(false);
const dialogRef = ref(null);
const templates = ref([]);
const templateToken = ref('');
const template = ref(null);
const signerName = ref('');
const isLoadingTemplate = ref(false);
const isSending = ref(false);
// "model": a ZapSign model filled here; "pdf": a contract already filled in (from HubSoft)
const mode = ref('model');
const pdfFile = ref(null);
const pdfName = ref('');
const contactSigner = ref('');
const MAX_PDF_BYTES = 10 * 1024 * 1024;

const missingRequired = computed(() => {
  if (!signerName.value.trim()) return true;
  if (mode.value === 'pdf') return !pdfFile.value || !pdfName.value.trim();
  return (
    !template.value ||
    template.value.fields.some(field => field.required && !field.value.trim())
  );
});

const loadDocuments = async () => {
  isLoading.value = true;
  try {
    const { data } = await ZapsignAPI.documents(props.conversationId);
    documents.value = data.payload;
    contactSigner.value = data.signer_name || '';
  } catch (error) {
    documents.value = [];
  } finally {
    isLoading.value = false;
  }
};

const openSend = async () => {
  template.value = null;
  templateToken.value = '';
  mode.value = 'model';
  pdfFile.value = null;
  pdfName.value = '';
  signerName.value = contactSigner.value;
  dialogRef.value.open();
  try {
    const { data } = await ZapsignAPI.templates();
    templates.value = data.payload;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('ZAPSIGN.ERROR'));
  }
};

const loadTemplate = async token => {
  if (!token) return;
  isLoadingTemplate.value = true;
  try {
    const { data } = await ZapsignAPI.template(token, props.conversationId);
    template.value = data;
    signerName.value = data.signer_name;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('ZAPSIGN.ERROR'));
  } finally {
    isLoadingTemplate.value = false;
  }
};

const pickPdf = event => {
  const [file] = event.target.files;
  if (!file) return;
  if (file.type !== 'application/pdf' || file.size > MAX_PDF_BYTES) {
    useAlert(t('ZAPSIGN.PDF_INVALID'));
    pdfFile.value = null;
    return;
  }
  pdfFile.value = file;
  pdfName.value ||= file.name.replace(/\.pdf$/i, '');
};

const sendPdf = () =>
  ZapsignAPI.sendPdf({
    conversationId: props.conversationId,
    file: pdfFile.value,
    name: pdfName.value.trim(),
    signerName: signerName.value.trim(),
  });

const sendModel = () =>
  ZapsignAPI.send({
    conversation_id: props.conversationId,
    template_token: template.value.token,
    template_name:
      templates.value.find(item => item.token === templateToken.value)?.name ||
      template.value.name,
    signer_name: signerName.value.trim(),
    answers: template.value.fields.map(({ variable, value }) => ({
      variable,
      value,
    })),
  });

const send = async () => {
  isSending.value = true;
  try {
    await (mode.value === 'pdf' ? sendPdf() : sendModel());
    dialogRef.value.close();
    useAlert(t('ZAPSIGN.SENT'));
    loadDocuments();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('ZAPSIGN.ERROR'));
  } finally {
    isSending.value = false;
  }
};

const copyLink = async document => {
  await navigator.clipboard.writeText(document.sign_url);
  useAlert(t('ZAPSIGN.LINK_COPIED'));
};

const sentOn = document => new Date(document.created_at).toLocaleString();

watch(templateToken, loadTemplate);

// ZapSign's answers (signed, refused, deleted) arrive as notes in the conversation: a new
// one refreshes the list, so the status changes without reopening the conversation
const currentChat = useMapGetter('getSelectedChat');
const lastZapsignNote = computed(() => {
  if (currentChat.value?.id !== props.conversationId) return null;
  const messages = currentChat.value.messages || [];
  const note = messages.findLast(message =>
    message.content?.includes('ZapSign')
  );
  return note?.id || null;
});
watch(lastZapsignNote, (id, previous) => {
  if (id && id !== previous) loadDocuments();
});
watch(() => props.conversationId, loadDocuments, { immediate: true });
</script>

<template>
  <div class="flex flex-col gap-3 p-4">
    <div class="flex items-center gap-2">
      <span class="text-heading-3 text-n-slate-12">
        {{ $t('ZAPSIGN.TITLE') }}
      </span>
      <HelpTip :title="$t('ZAPSIGN.TITLE')" :text="$t('ZAPSIGN.HELP')" />
      <Button
        type="button"
        class="ms-auto"
        icon="i-lucide-file-signature"
        :label="$t('ZAPSIGN.SEND')"
        xs
        @click="openSend"
      />
    </div>

    <p v-if="isLoading" class="mb-0 text-label-small text-n-slate-11">
      {{ $t('ZAPSIGN.LOADING') }}
    </p>
    <p
      v-else-if="!documents.length"
      class="mb-0 text-label-small text-n-slate-11"
    >
      {{ $t('ZAPSIGN.EMPTY') }}
    </p>
    <div
      v-for="document in documents"
      :key="document.id"
      class="flex flex-col gap-1 p-3 rounded-xl outline outline-1 outline-n-weak"
    >
      <div class="flex items-center gap-2">
        <span class="flex-1 text-body-main text-n-slate-12">
          {{ document.name }}
        </span>
        <span
          class="px-2 py-0.5 rounded-md text-label-small"
          :class="STATUS_STYLES[document.status]"
        >
          {{ $t(`ZAPSIGN.STATUS.${document.status}`) }}
        </span>
      </div>
      <span class="text-label-small text-n-slate-11">
        {{
          $t('ZAPSIGN.SENT_LINE', {
            by: document.sent_by || '—',
            date: sentOn(document),
            conversation: document.conversation_id,
          })
        }}
      </span>
      <div v-if="document.status === 'pending'">
        <Button
          type="button"
          icon="i-lucide-copy"
          :label="$t('ZAPSIGN.COPY_LINK')"
          slate
          faded
          xs
          @click="copyLink(document)"
        />
      </div>
    </div>

    <Dialog
      ref="dialogRef"
      :title="$t('ZAPSIGN.SEND_TITLE')"
      :description="$t('ZAPSIGN.SEND_DESCRIPTION')"
      :confirm-button-label="$t('ZAPSIGN.SEND_CONFIRM')"
      :disable-confirm-button="missingRequired"
      :is-loading="isSending"
      width="xl"
      overflow-y-auto
      @confirm="send"
    >
      <div class="flex flex-col gap-3">
        <div class="flex gap-2">
          <Button
            v-for="option in ['model', 'pdf']"
            :key="option"
            type="button"
            :label="$t(`ZAPSIGN.MODES.${option}`)"
            :icon="option === 'pdf' ? 'i-lucide-file-up' : 'i-lucide-file-text'"
            :slate="mode !== option"
            :faded="mode !== option"
            sm
            @click="mode = option"
          />
        </div>

        <template v-if="mode === 'pdf'">
          <p class="mb-0 text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.PDF_HINT') }}
          </p>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.PDF_FILE') }}
            <input
              type="file"
              accept="application/pdf"
              class="!mb-0"
              @change="pickPdf"
            />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.PDF_NAME') }}
            <input v-model="pdfName" type="text" class="!mb-0" />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.SIGNER') }}
            <input v-model="signerName" type="text" class="!mb-0" />
          </label>
        </template>

        <label
          v-if="mode === 'model'"
          class="flex flex-col gap-1 text-label-small text-n-slate-11"
        >
          {{ $t('ZAPSIGN.MODEL') }}
          <select v-model="templateToken" class="!mb-0">
            <option value="" disabled>{{ $t('ZAPSIGN.PICK_MODEL') }}</option>
            <option
              v-for="item in templates"
              :key="item.token"
              :value="item.token"
            >
              {{ item.name }}
            </option>
          </select>
        </label>
        <p
          v-if="mode === 'model' && isLoadingTemplate"
          class="mb-0 text-label-small text-n-slate-11"
        >
          {{ $t('ZAPSIGN.LOADING') }}
        </p>
        <template v-else-if="mode === 'model' && template">
          <p class="mb-0 text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.CHECK_HINT', { phone: template.phone || '—' }) }}
          </p>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.SIGNER') }}
            <input v-model="signerName" type="text" class="!mb-0" />
          </label>
          <label
            v-for="field in template.fields"
            :key="field.variable"
            class="flex flex-col gap-1 text-label-small text-n-slate-11"
          >
            {{ field.required ? `${field.label} *` : field.label }}
            <input v-model="field.value" type="text" class="!mb-0" />
          </label>
        </template>
      </div>
    </Dialog>
  </div>
</template>
