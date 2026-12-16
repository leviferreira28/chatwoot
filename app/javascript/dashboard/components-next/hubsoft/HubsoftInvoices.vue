<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useClipboard } from '@vueuse/core';
import QRCode from 'qrcode';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import { hubsoftMaxPromiseDays } from 'dashboard/composables/useConversationSideTabs';
import MessageAPI from 'dashboard/api/inbox/message';
import {
  promiseDayOptions,
  formatCurrency,
  formatDueDate,
  isOverdue,
  isSuspended,
  HUBSOFT_RESULT_ALERT,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import HubsoftSuspension from './HubsoftSuspension.vue';

// Open invoices of the service with everything the agent sends or copies for the
// customer (boleto, PIX with a copy button, QR code, the PDF file), plus the payment
// promise (trust unlock) while the service is suspended.
const props = defineProps({
  service: {
    type: Object,
    required: true,
  },
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const QR_CODE_SIZE = 480;

const { t } = useI18n();
const { copy } = useClipboard();

const invoices = ref([]);
const isLoadingInvoices = ref(false);
const isUnlocking = ref(false);
const sendingPdfId = ref(null);
const unlockDays = ref(1);
const unlockDayOptions = computed(() =>
  promiseDayOptions(hubsoftMaxPromiseDays.value)
);
const showUnlock = ref(false);

const placeLabel = computed(
  () => props.service.address_short || props.service.plan
);

const loadInvoices = async () => {
  isLoadingInvoices.value = true;
  try {
    const response = await HubsoftAPI.invoices(props.service.id);
    invoices.value = response.data.payload;
  } catch (error) {
    invoices.value = [];
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.LOAD_ERROR')
    );
  } finally {
    isLoadingInvoices.value = false;
  }
};

const invoiceDetails = invoice => ({
  date: formatDueDate(invoice.due_date),
  amount: formatCurrency(invoice.amount),
});

const sendToCustomer = async ({ message, files, contentAttributes }) => {
  try {
    await MessageAPI.create({
      conversationId: props.conversationId,
      message,
      files,
      contentAttributes,
      private: false,
    });
    useAlert(t('HUBSOFT.SENT'));
  } catch (error) {
    useAlert(t('HUBSOFT.SEND_ERROR'));
  }
};

const sendBoleto = invoice =>
  sendToCustomer({
    message: t('HUBSOFT.BOLETO_MESSAGE', {
      ...invoiceDetails(invoice),
      link: invoice.link || '',
      barcode: invoice.barcode || '',
    }),
  });

// WhatsApp shows the code with a "Copy Pix code" button on the official API (window open);
// the QR code engines send two texts, text_body and then the code alone; other channels get
// the message text
const sendPix = invoice =>
  sendToCustomer({
    message: t('HUBSOFT.PIX_MESSAGE', {
      ...invoiceDetails(invoice),
      pix: invoice.pix,
    }),
    contentAttributes: {
      kz_interactive: {
        type: 'pix',
        code: invoice.pix,
        body: t('HUBSOFT.PIX_BUTTON_MESSAGE', invoiceDetails(invoice)),
        text_body: t('HUBSOFT.PIX_TEXT_MESSAGE', invoiceDetails(invoice)),
        amount: Number(invoice.amount) || 0,
        invoice_id: invoice.id,
      },
    },
  });

// The server downloads the PDF from HubSoft and sends it as a file
const sendPdf = async invoice => {
  sendingPdfId.value = invoice.id;
  try {
    await HubsoftAPI.sendInvoicePdf({
      serviceId: props.service.id,
      invoiceId: invoice.id,
      conversationId: props.conversationId,
      caption: t('HUBSOFT.PDF_CAPTION', invoiceDetails(invoice)),
    });
    useAlert(t('HUBSOFT.SENT'));
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.SEND_ERROR')
    );
  } finally {
    sendingPdfId.value = null;
  }
};

// The QR code goes as an image so the customer can pay from another phone
const sendPixQrCode = async invoice => {
  try {
    const dataUrl = await QRCode.toDataURL(invoice.pix, {
      width: QR_CODE_SIZE,
      margin: 2,
    });
    const blob = await (await fetch(dataUrl)).blob();
    const file = new File([blob], `pix-${invoice.id}.png`, {
      type: 'image/png',
    });
    await sendToCustomer({
      message: t('HUBSOFT.QR_MESSAGE', invoiceDetails(invoice)),
      files: [file],
    });
  } catch (error) {
    useAlert(t('HUBSOFT.SEND_ERROR'));
  }
};

const copyText = async text => {
  await copy(text);
  useAlert(t('HUBSOFT.COPIED'));
};

const trustUnlock = async () => {
  isUnlocking.value = true;
  try {
    const response = await HubsoftAPI.trustUnlock({
      serviceId: props.service.id,
      days: unlockDays.value,
      conversationId: props.conversationId,
    });
    showUnlock.value = false;
    useAlert(response.data.message, HUBSOFT_RESULT_ALERT);
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.UNLOCK_ERROR'),
      HUBSOFT_RESULT_ALERT
    );
  } finally {
    isUnlocking.value = false;
  }
};

watch(
  () => props.service.id,
  () => {
    showUnlock.value = false;
    loadInvoices();
  },
  { immediate: true }
);
</script>

<template>
  <div class="flex flex-col gap-3">
    <div
      class="flex items-center justify-end gap-1 text-label-small text-n-slate-11"
    >
      {{ $t('HELP_TIP.INVOICES.TITLE') }}
      <HelpTip :text="$t('HELP_TIP.INVOICES.TEXT')" />
    </div>
    <HubsoftSuspension
      v-if="isSuspended(service)"
      :service="service"
      :invoices="invoices"
    />
    <Button
      v-if="isSuspended(service)"
      :label="$t('HUBSOFT.PAYMENT_PROMISE')"
      icon="i-lucide-handshake"
      :variant="showUnlock ? 'faded' : 'solid'"
      sm
      class="w-full"
      @click="showUnlock = !showUnlock"
    />
    <div
      v-if="showUnlock && isSuspended(service)"
      class="flex flex-col gap-2 p-2 rounded-md bg-n-amber-9/10"
    >
      <span class="text-label-small text-n-amber-11">
        {{ $t('HUBSOFT.TRUST_UNLOCK_OF', { place: placeLabel }) }}
      </span>
      <div class="flex flex-wrap items-center gap-2">
        <span class="text-label-small text-n-amber-11">
          {{ $t('HUBSOFT.TRUST_UNLOCK_DAYS') }}
        </span>
        <select v-model.number="unlockDays" class="!mb-0 !w-auto !py-1">
          <option v-for="days in unlockDayOptions" :key="days" :value="days">
            {{ days }}
          </option>
        </select>
        <Button
          :label="$t('HUBSOFT.TRUST_UNLOCK_CONFIRM')"
          :is-loading="isUnlocking"
          amber
          xs
          @click="trustUnlock"
        />
      </div>
    </div>

    <div class="flex items-center justify-between gap-2">
      <span class="text-label text-n-slate-12">
        {{ $t('HUBSOFT.INVOICES') }}
      </span>
      <Button
        v-tooltip.top="$t('HUBSOFT.RELOAD')"
        icon="i-lucide-refresh-cw"
        :is-loading="isLoadingInvoices"
        slate
        ghost
        xs
        @click="loadInvoices"
      />
    </div>
    <p
      v-if="!isLoadingInvoices && !invoices.length"
      class="text-label-small text-n-slate-11"
    >
      {{ $t('HUBSOFT.NO_OPEN_INVOICES') }}
    </p>
    <div
      v-for="invoice in invoices"
      :key="invoice.id"
      class="flex flex-col gap-2 p-2.5 rounded-lg border border-n-weak bg-n-alpha-1"
    >
      <div class="grid grid-cols-3 gap-2 text-label-small">
        <div class="flex flex-col">
          <span class="text-n-slate-11">{{ $t('HUBSOFT.DUE_DATE') }}</span>
          <span class="text-n-slate-12 tabular-nums">
            {{ formatDueDate(invoice.due_date) }}
          </span>
        </div>
        <div class="flex flex-col">
          <span class="text-n-slate-11">{{ $t('HUBSOFT.AMOUNT') }}</span>
          <span class="text-n-slate-12 tabular-nums">
            {{ formatCurrency(invoice.amount) }}
          </span>
        </div>
        <div class="flex flex-col items-end">
          <span class="text-n-slate-11">{{ $t('HUBSOFT.STATUS') }}</span>
          <span
            class="px-1.5 rounded"
            :class="
              isOverdue(invoice)
                ? 'bg-n-ruby-9/10 text-n-ruby-11'
                : 'bg-n-alpha-2 text-n-slate-11'
            "
          >
            {{ invoice.status }}
          </span>
        </div>
      </div>
      <div class="flex flex-wrap gap-1.5">
        <Button
          v-if="invoice.link || invoice.barcode"
          :label="$t('HUBSOFT.SEND_BOLETO')"
          icon="i-lucide-send"
          xs
          @click="sendBoleto(invoice)"
        />
        <Button
          v-if="invoice.pix"
          :label="$t('HUBSOFT.SEND_PIX')"
          icon="i-lucide-send"
          xs
          @click="sendPix(invoice)"
        />
        <Button
          v-if="invoice.pix"
          :label="$t('HUBSOFT.SEND_QR')"
          icon="i-lucide-qr-code"
          xs
          @click="sendPixQrCode(invoice)"
        />
        <Button
          v-if="invoice.link"
          :label="$t('HUBSOFT.SEND_PDF')"
          icon="i-lucide-file-text"
          :is-loading="sendingPdfId === invoice.id"
          xs
          @click="sendPdf(invoice)"
        />
      </div>
      <div class="flex flex-wrap gap-1.5">
        <Button
          v-if="invoice.pix"
          :label="$t('HUBSOFT.COPY_PIX')"
          icon="i-lucide-copy"
          slate
          faded
          xs
          @click="copyText(invoice.pix)"
        />
        <Button
          v-if="invoice.barcode"
          :label="$t('HUBSOFT.COPY_BARCODE')"
          icon="i-lucide-barcode"
          slate
          faded
          xs
          @click="copyText(invoice.barcode)"
        />
        <a
          v-if="invoice.link"
          :href="invoice.link"
          target="_blank"
          rel="noopener noreferrer"
          class="inline-flex items-center gap-1 px-2 h-6 rounded-md bg-n-alpha-2 text-n-slate-12 text-label-small hover:bg-n-alpha-3"
        >
          <span class="i-lucide-external-link size-3" />
          {{ $t('HUBSOFT.OPEN_PDF') }}
        </a>
      </div>
    </div>
  </div>
</template>
