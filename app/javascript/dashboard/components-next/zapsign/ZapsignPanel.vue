<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import {
  isKzSignatureEnabled,
  isZapsignEnabled,
} from 'dashboard/composables/useConversationSideTabs';
import KzSignaturesAPI from 'dashboard/api/kzSignatures';
import { CONTRACT_PROVIDERS, KZCHAT, ZAPSIGN } from './contractProviders';

// "Contratos" of the conversation's contact: where each one stands, sending a new one with
// KzSign or ZapSign (whichever the account has; both, a choice) by attaching the contract
// already filled in, as a PDF or a Word file (the contract models are for the AI agents; what the
// customer goes through is set by the administrator in Integração), and canceling one still
// waiting (who sent it and administrators: the server says which ones).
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
const signerName = ref('');
const isSending = ref(false);
const pdfFile = ref(null);
const pdfName = ref('');
// The signer's name read from the PDF (the agent only checks it); typing replaces it
const signerFromPdf = ref(false);
const cancelDialogRef = ref(null);
const canceling = ref(null);
const cancelReason = ref('');
const notifyCustomer = ref(false);
const isCanceling = ref(false);
const approveDialogRef = ref(null);
const approving = ref(null);
const isApproving = ref(false);
// The AI check holding a KzSign contract: the team looks at the refused photos (in the note)
const IDENTITY_HELD = ['mismatch', 'locked'];
const identityHeld = document =>
  IDENTITY_HELD.includes(document.identity?.state);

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

const missingRequired = computed(
  () => !signerName.value.trim() || !pdfFile.value || !pdfName.value.trim()
);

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

const resetForm = () => {
  pdfFile.value = null;
  pdfName.value = '';
  signerName.value = contactSigner.value;
  signerFromPdf.value = false;
};

const openSend = () => {
  [provider.value] = providers.value;
  resetForm();
  dialogRef.value.open();
};

const pickProvider = key => {
  provider.value = key;
  resetForm();
};

// The client's name written in the PDF (HubSoft's terms), in place of the contact's name;
// a PDF without it, or an account without KzSign, keeps the name as it was
const fillSignerFromPdf = async file => {
  signerFromPdf.value = false;
  try {
    const { data } = await KzSignaturesAPI.pdfSigner(file);
    if (!data.name || pdfFile.value !== file) return;
    signerName.value = data.name;
    signerFromPdf.value = true;
  } catch (error) {
    // the name stays as it was
  }
};

// A filled contract: a PDF or a Word file (.docx, turned into PDF by the server)
const isContractFile = file =>
  file.type === 'application/pdf' || /\.docx$/i.test(file.name);

const pickPdf = event => {
  const [file] = event.target.files;
  if (!file) return;
  if (!isContractFile(file) || file.size > MAX_PDF_BYTES) {
    useAlert(t('ZAPSIGN.PDF_INVALID'));
    pdfFile.value = null;
    return;
  }
  pdfFile.value = file;
  pdfName.value ||= file.name.replace(/\.(pdf|docx)$/i, '');
  fillSignerFromPdf(file);
};

const sendPdf = () =>
  api.value.sendPdf({
    conversationId: props.conversationId,
    file: pdfFile.value,
    name: pdfName.value.trim(),
    signerName: signerName.value.trim(),
  });

const send = async () => {
  isSending.value = true;
  try {
    await sendPdf();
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

const openApprove = document => {
  approving.value = document;
  approveDialogRef.value.open();
};

const approveIdentity = async () => {
  isApproving.value = true;
  try {
    await KzSignaturesAPI.approveIdentity(approving.value.id);
    approveDialogRef.value.close();
    useAlert(t('ZAPSIGN.APPROVE.DONE'));
    loadDocuments();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('ZAPSIGN.ERROR'));
  } finally {
    isApproving.value = false;
  }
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
      <p
        v-if="identityHeld(document)"
        class="flex items-start gap-1.5 mb-0 text-label-small text-n-ruby-11"
      >
        <span class="i-lucide-shield-alert size-4 shrink-0" />
        {{
          document.identity.state === 'locked'
            ? $t('ZAPSIGN.APPROVE.LOCKED')
            : $t('ZAPSIGN.APPROVE.MISMATCH')
        }}
      </p>
      <div v-if="document.status === 'pending'" class="flex flex-wrap gap-2">
        <Button
          v-if="identityHeld(document) && document.identity.approvable"
          type="button"
          icon="i-lucide-shield-check"
          :label="$t('ZAPSIGN.APPROVE.BUTTON')"
          teal
          xs
          @click="openApprove(document)"
        />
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
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('ZAPSIGN.PDF_HINT') }}
        </p>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('ZAPSIGN.PDF_FILE') }}
          <input
            type="file"
            accept="application/pdf,.docx,application/vnd.openxmlformats-officedocument.wordprocessingml.document"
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
          <input
            v-model="signerName"
            type="text"
            class="!mb-0"
            @input="signerFromPdf = false"
          />
          <span
            v-if="signerFromPdf"
            class="flex items-center gap-1 text-n-teal-11"
          >
            <span class="i-lucide-file-check size-3.5" />
            {{ $t('ZAPSIGN.SIGNER_FROM_PDF') }}
          </span>
        </label>
      </div>
    </Dialog>

    <Dialog
      ref="approveDialogRef"
      type="alert"
      :title="$t('ZAPSIGN.APPROVE.TITLE')"
      :description="
        $t('ZAPSIGN.APPROVE.DESCRIPTION', { contract: approving?.name || '' })
      "
      :confirm-button-label="$t('ZAPSIGN.APPROVE.CONFIRM')"
      :is-loading="isApproving"
      @confirm="approveIdentity"
    />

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
