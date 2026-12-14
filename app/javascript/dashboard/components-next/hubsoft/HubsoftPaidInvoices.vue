<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import HubsoftAPI from 'dashboard/api/hubsoft';
import { formatCurrency } from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';

// Invoices of the service paid in the last 120 days: due date, payment date, amount and
// how it was charged. Loaded on demand, when the customer says they already paid.
const props = defineProps({
  serviceId: { type: Number, required: true },
});

const KNOWN_KINDS = [
  'boleto_bancario',
  'pix',
  'cartao_credito',
  'debito_automatico',
];

const invoices = ref(null);
const isLoading = ref(false);
const errorMessage = ref('');

const { t } = useI18n();

const kindLabel = kind =>
  KNOWN_KINDS.includes(kind)
    ? t(`HUBSOFT.PAID_INVOICES.KINDS.${kind.toUpperCase()}`)
    : (kind || '').replace(/_/g, ' ');

const load = async () => {
  isLoading.value = true;
  errorMessage.value = '';
  try {
    const { data } = await HubsoftAPI.paidInvoices(props.serviceId);
    invoices.value = data.payload;
  } catch (error) {
    invoices.value = null;
    errorMessage.value = error?.response?.data?.error || '';
  } finally {
    isLoading.value = false;
  }
};

watch(
  () => props.serviceId,
  () => {
    invoices.value = null;
  }
);
</script>

<template>
  <div class="flex flex-col gap-2 pt-3 border-t border-n-weak">
    <Button
      :label="$t('HUBSOFT.PAID_INVOICES.BUTTON')"
      icon="i-lucide-badge-check"
      :is-loading="isLoading"
      slate
      faded
      sm
      @click="load"
    />
    <p v-if="errorMessage" class="mb-0 text-label-small text-n-ruby-11">
      {{ errorMessage }}
    </p>
    <template v-if="invoices">
      <p v-if="!invoices.length" class="mb-0 text-label-small text-n-slate-11">
        {{ $t('HUBSOFT.PAID_INVOICES.EMPTY') }}
      </p>
      <div
        v-for="invoice in invoices"
        :key="invoice.id"
        class="flex items-center justify-between gap-2 p-2 rounded-lg border border-n-weak bg-n-alpha-1 text-label-small"
      >
        <span class="flex flex-col gap-0.5">
          <span class="text-n-slate-12 tabular-nums">
            {{ $t('HUBSOFT.PAID_INVOICES.PAID_ON', { date: invoice.paid_on }) }}
          </span>
          <span class="text-n-slate-11 tabular-nums">
            {{ $t('HUBSOFT.PAID_INVOICES.DUE', { date: invoice.due_date }) }}
            <template v-if="invoice.kind">
              · {{ kindLabel(invoice.kind) }}
            </template>
          </span>
        </span>
        <span class="font-medium text-n-teal-11 tabular-nums">
          {{ formatCurrency(invoice.amount_paid ?? invoice.amount) }}
        </span>
      </div>
    </template>
  </div>
</template>
