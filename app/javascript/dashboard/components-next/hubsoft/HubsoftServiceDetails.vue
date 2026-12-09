<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useClipboard } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import MessageAPI from 'dashboard/api/inbox/message';
import {
  TRUST_UNLOCK_DAYS,
  formatCurrency,
  formatDueDate,
  statusClass,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';

// The service (contract) being handled: status, connection, open invoices that can be
// sent in the conversation, and trust unlock.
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

const connectionClass = computed(() => {
  if (props.service.connected === true) return 'bg-n-teal-9';
  if (props.service.connected === false) return 'bg-n-ruby-9';
  return 'bg-n-slate-8';
});

const loadInvoices = async () => {
  isLoadingInvoices.value = true;
  try {
    const response = await HubsoftAPI.invoices(props.service.id);
    invoices.value = response.data.payload;
  } catch (error) {
    invoices.value = [];
    useAlert(error?.response?.data?.message || t('HUBSOFT.LOAD_ERROR'));
  } finally {
    isLoadingInvoices.value = false;
  }
};

const invoiceDetails = invoice => ({
  date: formatDueDate(invoice.due_date),
  amount: formatCurrency(invoice.amount),
});

const sendToCustomer = async message => {
  try {
    await MessageAPI.create({
      conversationId: props.conversationId,
      message,
      private: false,
    });
    useAlert(t('HUBSOFT.SENT'));
  } catch (error) {
    useAlert(t('HUBSOFT.SEND_ERROR'));
  }
};

const sendBoleto = invoice =>
  sendToCustomer(
    t('HUBSOFT.BOLETO_MESSAGE', {
      ...invoiceDetails(invoice),
      link: invoice.link || '',
      barcode: invoice.barcode || '',
    })
  );

const sendPix = invoice =>
  sendToCustomer(
    t('HUBSOFT.PIX_MESSAGE', { ...invoiceDetails(invoice), pix: invoice.pix })
  );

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
    useAlert(error?.response?.data?.message || t('HUBSOFT.UNLOCK_ERROR'));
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
    <div class="flex flex-col gap-1.5">
      <div class="flex items-center justify-between gap-2">
        <span class="text-body-main text-n-slate-12">{{ service.plan }}</span>
        <span
          class="flex-shrink-0 px-2 py-0.5 rounded-md text-label-small"
          :class="statusClass(service.status_key)"
        >
          {{ service.status }}
        </span>
      </div>
      <span class="text-label-small text-n-slate-11">
        {{ formatCurrency(service.price) }}
        <template v-if="service.login">
          {{ $t('HUBSOFT.LOGIN', { login: service.login }) }}
        </template>
      </span>
      <span v-if="service.address" class="text-label-small text-n-slate-11">
        {{ service.address }}
      </span>
      <span
        v-if="service.connection_text"
        class="flex items-center gap-1.5 text-label-small text-n-slate-11"
      >
        <span
          class="size-2 flex-shrink-0 rounded-full"
          :class="connectionClass"
        />
        {{ service.connection_text }}
        <template v-if="service.last_ip">
          {{ $t('HUBSOFT.LAST_IP', { ip: service.last_ip }) }}
        </template>
      </span>
    </div>

    <div class="flex flex-col gap-2">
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
        class="flex flex-col gap-1.5 p-2 rounded-md bg-n-alpha-1"
      >
        <div class="flex items-center justify-between gap-2">
          <span class="text-label-small text-n-slate-12 tabular-nums">
            {{ $t('HUBSOFT.INVOICE_LINE', invoiceDetails(invoice)) }}
          </span>
          <span
            class="text-label-small"
            :class="
              invoice.status === 'vencido'
                ? 'text-n-ruby-11'
                : 'text-n-slate-11'
            "
          >
            {{ invoice.status }}
          </span>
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
            v-if="invoice.barcode"
            v-tooltip.top="$t('HUBSOFT.COPY_BARCODE')"
            icon="i-lucide-copy"
            slate
            faded
            xs
            @click="copyText(invoice.barcode)"
          />
        </div>
      </div>
    </div>

    <div class="flex flex-col gap-2">
      <Button
        :label="$t('HUBSOFT.TRUST_UNLOCK')"
        icon="i-lucide-unlock"
        slate
        faded
        xs
        class="self-start"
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
    </div>
  </div>
</template>
