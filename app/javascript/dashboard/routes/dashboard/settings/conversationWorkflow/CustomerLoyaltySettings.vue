<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';

// Carteirização: for how many days a customer kept with "Fidelizar cliente" goes straight back
// to their agent (empty turns it off), and whether agents may keep customers; administrators
// always can.
const MIN_DAYS = 1;
const MAX_DAYS = 365;

const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const days = ref(currentAccount.value?.settings?.loyalty_days ?? null);
const agentsAllowed = ref(
  currentAccount.value?.settings?.agents_mark_loyalty === true
);
const isSaving = ref(false);

watch(currentAccount, account => {
  days.value = account?.settings?.loyalty_days ?? null;
  agentsAllowed.value = account?.settings?.agents_mark_loyalty === true;
});

const save = async () => {
  const value = Math.round(Number(days.value));
  const loyaltyDays = value >= MIN_DAYS ? Math.min(value, MAX_DAYS) : null;
  isSaving.value = true;
  try {
    await updateAccount(
      {
        loyalty_days: loyaltyDays,
        agents_mark_loyalty: agentsAllowed.value,
      },
      { silent: true }
    );
    days.value = loyaltyDays;
    useAlert(t('CUSTOMER_LOYALTY.SAVED'));
  } catch (error) {
    useAlert(t('CUSTOMER_LOYALTY.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-4 w-full px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ t('CUSTOMER_LOYALTY.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('CUSTOMER_LOYALTY.NOTE') }}
      </p>
    </div>
    <label class="flex items-center gap-3 text-body-main text-n-slate-12">
      <input
        v-model="days"
        type="number"
        class="!mb-0 !w-24"
        :min="MIN_DAYS"
        :max="MAX_DAYS"
        :placeholder="t('CUSTOMER_LOYALTY.OFF')"
      />
      {{ t('CUSTOMER_LOYALTY.DAYS') }}
    </label>
    <div class="flex items-center justify-between gap-4">
      <span class="text-body-main text-n-slate-12">
        {{ t('CUSTOMER_LOYALTY.AGENTS_ALLOWED') }}
      </span>
      <Switch v-model="agentsAllowed" class="flex-shrink-0" />
    </div>
    <div class="flex justify-end">
      <NextButton
        :label="t('CUSTOMER_LOYALTY.SAVE')"
        :is-loading="isSaving"
        sm
        @click="save"
      />
    </div>
  </div>
</template>
