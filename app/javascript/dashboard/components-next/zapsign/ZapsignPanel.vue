<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import KzSignatureOptions from './KzSignatureOptions.vue';
import {
  isKzSignatureEnabled,
  isZapsignEnabled,
} from 'dashboard/composables/useConversationSideTabs';
import { CONTRACT_PROVIDERS, KZCHAT, ZAPSIGN } from './contractProviders';

// "Contratos" of the conversation's contact: where each one stands, sending a new one with
// KzSign or ZapSign (whichever the account has; both, a choice), from a model with its fields
// filled from what KzChat knows or from a PDF already filled in (with KzSign, what the customer
// goes through may be changed for that send), and canceling one still waiting (who sent it and
// administrators: the server says which ones).
const props = defineProps({
  conversationId: { type: Number, required: true },
});

const { t } = useI18n();

const STATUS_STYLES = {
  pending: 'bg-n-amber-3 text-n-amber-11',
  signing: 'bg-n-blue-3 text-n-blue-11',
  signed: 'bg-n-teal-3 text-n-teal-11',
  refused: 'bg-n-ruby-3 text-n-ruby-11',
  failed: 'bg-n-ruby-3 text-n-ruby-11',
  expired: 'bg-n-alpha-2 text-n-slate-11',
  deleted: 'bg-n-alpha-2 text-n-slate-11',
  canceled: 'bg-n-alpha-2 text-n-slate-11',
};
const MAX_PDF_BYTES = 10 * 1024 * 1024;

const documents = ref([]);
const isLoading = ref(false);
const dialogRef = ref(null);
const provider = ref(KZCHAT);
const templates = ref([]);
const templateKey = ref('');
const template = ref(null);
const signerName = ref('');
const isLoadingTemplate = ref(false);
const isSending = ref(false);
// "model": a model filled here; "pdf": a contract already filled in (from HubSoft)
const mode = ref('model');
const pdfFile = ref(null);
const pdfName = ref('');
// KzSign: what the customer goes through for this send (the model's or the defaults)
const defaultOptions = ref(null);
const sendOptions = ref(null);
const cancelDialogRef = ref(null);
const canceling = ref(null);
const cancelReason = ref('');
const notifyCustomer = ref(false);
const isCanceling = ref(false);

const currentChat = useMapGetter('getSelectedChat');
const contactSigner = computed(() =>
  currentChat.value?.id === props.conversationId
    ? currentChat.value.meta?.sender?.name || ''
    : ''
);

const providers = computed(() =>
  [
    isKzSignatureEnabled.value && KZCHAT,
    isZapsignEnabled.value && ZAPSIGN,
  ].filter(Boolean)
);
const api = computed(() => CONTRACT_PROVIDERS[provider.value]);

const missingRequired = computed(() => {
  if (!signerName.value.trim()) return true;
  if (mode.value === 'pdf') return !pdfFile.value || !pdfName.value.trim();
  return (
    !template.value ||
    template.value.fields.some(field => field.required && !field.value.trim())
  );
});

// Both kinds of contract of the contact, the newest first
const loadDocuments = async () => {
  isLoading.value = true;
  const lists = await Promise.all(
    providers.value.map(key =>
      CONTRACT_PROVIDERS[key]
        .documents(props.conversationId)
        .then(items => items.map(item => ({ ...item, provider: key })))
        .catch(() => [])
    )
  );
  documents.value = lists
    .flat()
    .sort((a, b) => new Date(b.created_at) - new Date(a.created_at));
  isLoading.value = false;
};

const loadTemplates = async () => {
  templates.value = [];
  try {
    const { items, defaultOptions: defaults } = await api.value.templates();
    templates.value = items;
    defaultOptions.value = defaults;
    sendOptions.value = defaults && { ...defaults };
  } catch (error) {
    useAlert(error?.response?.data?.error || t('ZAPSIGN.ERROR'));
  }
};

const resetForm = () => {
  template.value = null;
  templateKey.value = '';
  mode.value = 'model';
  pdfFile.value = null;
  pdfName.value = '';
  signerName.value = contactSigner.value;
  sendOptions.value = defaultOptions.value && { ...defaultOptions.value };
};

const pickMode = option => {
  mode.value = option;
  const source = option === 'model' ? template.value?.options : null;
  sendOptions.value = defaultOptions.value && {
    ...(source || defaultOptions.value),
  };
};

// The options show once there is something to send: a PDF, or a model loaded
const showsOptions = computed(
  () => sendOptions.value && (mode.value === 'pdf' || template.value)
);

const openSend = () => {
  [provider.value] = providers.value;
  resetForm();
  dialogRef.value.open();
  loadTemplates();
};

const pickProvider = key => {
  provider.value = key;
  resetForm();
  loadTemplates();
};

const loadTemplate = async key => {
  if (!key) return;
  isLoadingTemplate.value = true;
  try {
    template.value = await api.value.template(key, props.conversationId);
    signerName.value = template.value.signer_name || contactSigner.value;
    if (template.value.options)
      sendOptions.value = { ...template.value.options };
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
  api.value.sendPdf({
    conversationId: props.conversationId,
    file: pdfFile.value,
    name: pdfName.value.trim(),
    signerName: signerName.value.trim(),
    options: sendOptions.value,
  });

const sendModel = () =>
  api.value.sendModel({
    conversationId: props.conversationId,
    key: templateKey.value,
    name:
      templates.value.find(item => item.key === templateKey.value)?.name ||
      template.value.name,
    signerName: signerName.value.trim(),
    answers: template.value.fields.map(({ variable, value }) => ({
      variable,
      value,
    })),
    options: sendOptions.value,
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

const openCancel = document => {
  canceling.value = document;
  cancelReason.value = '';
  notifyCustomer.value = false;
  cancelDialogRef.value.open();
};

const cancelContract = async () => {
  isCanceling.value = true;
  try {
    await CONTRACT_PROVIDERS[canceling.value.provider].cancel(
      canceling.value.id,
      {
        reason: cancelReason.value.trim(),
        notifyCustomer: notifyCustomer.value,
      }
    );
    cancelDialogRef.value.close();
    useAlert(t('ZAPSIGN.CANCEL.DONE'));
    loadDocuments();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('ZAPSIGN.ERROR'));
  } finally {
    isCanceling.value = false;
  }
};

watch(templateKey, loadTemplate);

// The answers of ZapSign and of the KzSign (signed, refused...) arrive as notes
// in the conversation (older notes still say Assinatura KzChat): a new one refreshes the list,
// so the status changes by itself
const lastContractNote = computed(() => {
  if (currentChat.value?.id !== props.conversationId) return null;
  const messages = currentChat.value.messages || [];
  const note = messages.findLast(
    message =>
      message.content?.includes('ZapSign') ||
      message.content?.includes('KzSign') ||
      message.content?.includes('Assinatura KzChat')
  );
  return note?.id || null;
});
watch(lastContractNote, (id, previous) => {
  if (id && id !== previous) loadDocuments();
});
watch(
  [() => props.conversationId, () => providers.value.join()],
  loadDocuments,
  { immediate: true }
);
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
          v-if="providers.length > 1"
          class="text-label-small text-n-slate-10"
        >
          {{ $t(`ZAPSIGN.PROVIDERS.${document.provider}`) }}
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
      <div v-if="document.status === 'pending'" class="flex flex-wrap gap-2">
        <Button
          type="button"
          icon="i-lucide-copy"
          :label="$t('ZAPSIGN.COPY_LINK')"
          slate
          faded
          xs
          @click="copyLink(document)"
        />
        <Button
          v-if="document.cancelable"
          type="button"
          icon="i-lucide-ban"
          :label="$t('ZAPSIGN.CANCEL.BUTTON')"
          ruby
          ghost
          xs
          @click="openCancel(document)"
        />
      </div>
      <a
        v-if="document.signed_pdf_url"
        :href="document.signed_pdf_url"
        target="_blank"
        rel="noopener noreferrer"
        class="text-label-small text-n-blue-11 underline"
      >
        {{ $t('ZAPSIGN.DOWNLOAD_SIGNED') }}
      </a>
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
        <div v-if="providers.length > 1" class="flex flex-col gap-1">
          <span class="text-label-small text-n-slate-11">
            {{ $t('ZAPSIGN.PROVIDER') }}
          </span>
          <div class="flex gap-2">
            <Button
              v-for="option in providers"
              :key="option"
              type="button"
              :label="$t(`ZAPSIGN.PROVIDERS.${option}`)"
              :slate="provider !== option"
              :faded="provider !== option"
              sm
              @click="pickProvider(option)"
            />
          </div>
        </div>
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
            @click="pickMode(option)"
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
          <select v-model="templateKey" class="!mb-0">
            <option value="" disabled>{{ $t('ZAPSIGN.PICK_MODEL') }}</option>
            <option v-for="item in templates" :key="item.key" :value="item.key">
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
            {{
              $t('ZAPSIGN.CHECK_HINT', {
                phone:
                  template.phone ||
                  currentChat?.meta?.sender?.phone_number ||
                  '—',
              })
            }}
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

        <details
          v-if="showsOptions"
          class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1"
        >
          <summary class="cursor-pointer text-label text-n-slate-12">
            {{ $t('KZ_SIGNATURE.OPTIONS.SEND_TITLE') }}
          </summary>
          <p class="mt-2 mb-3 text-label-small text-n-slate-11">
            {{ $t('KZ_SIGNATURE.OPTIONS.SEND_HINT') }}
          </p>
          <KzSignatureOptions v-model="sendOptions" />
        </details>
      </div>
    </Dialog>

    <Dialog
      ref="cancelDialogRef"
      type="alert"
      :title="$t('ZAPSIGN.CANCEL.TITLE')"
      :description="
        $t('ZAPSIGN.CANCEL.DESCRIPTION', { contract: canceling?.name || '' })
      "
      :confirm-button-label="$t('ZAPSIGN.CANCEL.CONFIRM')"
      :disable-confirm-button="!cancelReason.trim()"
      :is-loading="isCanceling"
      @confirm="cancelContract"
    >
      <div class="flex flex-col gap-3">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('ZAPSIGN.CANCEL.REASON') }}
          <input
            v-model="cancelReason"
            type="text"
            maxlength="500"
            class="!mb-0"
            :placeholder="$t('ZAPSIGN.CANCEL.REASON_PLACEHOLDER')"
          />
        </label>
        <label class="flex items-center gap-2 text-label-small text-n-slate-12">
          <input v-model="notifyCustomer" type="checkbox" class="!mb-0" />
          {{ $t('ZAPSIGN.CANCEL.NOTIFY') }}
        </label>
      </div>
    </Dialog>
  </div>
</template>
