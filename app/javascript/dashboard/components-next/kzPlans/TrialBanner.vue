<script setup>
import { computed } from 'vue';
import { format } from 'date-fns';
import { useAccount } from 'dashboard/composables/useAccount';
import { useAdmin } from 'dashboard/composables/useAdmin';

// Free trial of the plan picked at sign-up: administrators see until when it lasts, since
// the account is suspended after it until KzNet releases it
const { currentAccount } = useAccount();
const { isAdmin } = useAdmin();

const trialEndsAt = computed(() => currentAccount.value?.trial_ends_at);
const daysLeft = computed(() =>
  Math.max(Math.ceil((trialEndsAt.value * 1000 - Date.now()) / 86400000), 0)
);
const endDate = computed(() =>
  trialEndsAt.value ? format(new Date(trialEndsAt.value * 1000), 'dd/MM') : ''
);
</script>

<template>
  <div
    v-if="isAdmin && trialEndsAt"
    class="flex flex-wrap items-center justify-center gap-x-2 gap-y-1 px-4 py-1.5 bg-n-iris-9 text-white text-label-small"
  >
    <span class="i-lucide-gift size-4 shrink-0" />
    {{ $t('KZ_TRIAL.BANNER', { date: endDate, days: daysLeft }) }}
  </div>
</template>
