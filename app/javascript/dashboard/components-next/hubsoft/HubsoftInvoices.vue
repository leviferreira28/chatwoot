<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useClipboard } from '@vueuse/core';
import QRCode from 'qrcode';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import MessageAPI from 'dashboard/api/inbox/message';
import {
  TRUST_UNLOCK_DAYS,
  formatCurrency,
  formatDueDate,
  isOverdue,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';

// Open invoices of the service with everything the agent sends or copies for the
// customer (boleto, PIX, QR code, PDF), plus the payment promise (trust unlock).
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
const unlockDays = ref(TRUST_UNLOCK_DAYS[0]);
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

const sendToCustomer = async ({ message, files }) => {
  try {
    await MessageAPI.create({
      conversationId: props.conversationId,
      message,
      files,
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

const sendPix = invoice =>
  sendToCustomer({
    message: t('HUBSOFT.PIX_MESSAGE', {
      ...invoiceDetails(invoice),
      pix: invoice.pix,
    }),
  });

const sendPdf = invoice =>
  sendToCustomer({
    message: t('HUBSOFT.PDF_MESSAGE', {
      ...invoiceDetails(invoice),
      link: invoice.link,
    }),
  });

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
    useAlert(response.data.message);
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.UNLOCK_ERROR')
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
    <Button
      :label="$t('HUBSOFT.PAYMENT_PROMISE')"
      icon="i-lucide-handshake"
      :variant="showUnlock ? 'faded' : 'solid'"
      sm
      class="w-full"
      @click="showUnlock = !showUnlock"
    />
    <div
      v-if="showUnlock"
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
          <option v-for="days in TRUST_UNLOCK_DAYS" :key="days" :value="days">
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
