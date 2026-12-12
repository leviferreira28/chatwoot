<script setup>
import { ref, watch } from 'vue';
import HubsoftAPI from 'dashboard/api/hubsoft';
import { formatCurrency } from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';

// Payment receipts of the customer in the last months: what was paid, when, how and
// which invoices it settled. Loaded on demand, when the customer says they already paid.
const props = defineProps({
  customerId: { type: Number, required: true },
});

const receipts = ref(null);
const isLoading = ref(false);
const errorMessage = ref('');

const formatDate = date => (date || '').split('-').reverse().join('/');

const load = async () => {
  isLoading.value = true;
  errorMessage.value = '';
  try {
    const { data } = await HubsoftAPI.receipts(props.customerId);
    receipts.value = data.payload;
  } catch (error) {
    receipts.value = null;
    errorMessage.value = error?.response?.data?.error || '';
  } finally {
    isLoading.value = false;
  }
};

watch(
  () => props.customerId,
  () => {
    receipts.value = null;
  }
);
</script>

<template>
  <div class="flex flex-col gap-2 pt-3 border-t border-n-weak">
    <Button
      :label="$t('HUBSOFT.RECEIPTS.BUTTON')"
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
    <template v-if="receipts">
      <p v-if="!receipts.length" class="mb-0 text-label-small text-n-slate-11">
        {{ $t('HUBSOFT.RECEIPTS.EMPTY') }}
      </p>
      <div
        v-for="receipt in receipts"
        :key="receipt.id"
        class="flex flex-col gap-0.5 p-2 rounded-lg border border-n-weak bg-n-alpha-1 text-label-small"
      >
        <div class="flex items-center justify-between gap-2">
          <span class="text-n-slate-12 tabular-nums">
            {{
              $t('HUBSOFT.RECEIPTS.PAID_ON', {
                date: formatDate(receipt.paid_on),
              })
            }}
          </span>
          <span class="font-medium text-n-teal-11 tabular-nums">
            {{ formatCurrency(receipt.amount) }}
          </span>
        </div>
        <span v-if="receipt.methods.length" class="text-n-slate-11">
          {{ receipt.methods.join(', ') }}
        </span>
        <span
          v-for="(charge, index) in receipt.charges"
          :key="index"
          class="text-n-slate-11"
        >
          {{
            $t('HUBSOFT.RECEIPTS.CHARGE', {
              description: charge.description,
              due: formatDate(charge.due_date),
              amount: formatCurrency(charge.amount),
            })
          }}
        </span>
        <span class="text-n-slate-10 tabular-nums">
          {{ $t('HUBSOFT.RECEIPTS.NUMBER', { number: receipt.number }) }}
        </span>
      </div>
    </template>
  </div>
</template>
