<script setup>
import { computed, onMounted, ref } from 'vue';
import { getPublicPlans } from '../../api/kzPlans';
import { formatPlanPrice } from 'dashboard/helper/kzPlans';
import kzchatLogo from 'dashboard/assets/images/kzchat-logo.png';
import Spinner from 'shared/components/Spinner.vue';

// Public pricing page (/precos): the plans the Super Admin lists, each leading to the sign-up
const plans = ref([]);
const signupEnabled = ref(false);
const isLoading = ref(true);

const hasPlans = computed(() => plans.value.length > 0);

const signupRoute = plan => ({
  name: 'auth_signup',
  query: { plan: plan.id },
});

onMounted(async () => {
  try {
    const data = await getPublicPlans();
    plans.value = data.plans;
    signupEnabled.value = data.signup_enabled;
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <main class="min-h-screen w-full bg-n-background px-4 py-12">
    <div class="mx-auto flex max-w-6xl flex-col items-center gap-10">
      <img :src="kzchatLogo" alt="" class="h-10 w-auto" />
      <div class="flex flex-col items-center gap-2 text-center">
        <h1 class="m-0 text-3xl font-semibold text-n-slate-12">
          {{ $t('KZ_PRICING.TITLE') }}
        </h1>
        <p class="m-0 max-w-xl text-base text-n-slate-11">
          {{ $t('KZ_PRICING.SUBTITLE') }}
        </p>
      </div>

      <Spinner v-if="isLoading" />
      <p v-else-if="!hasPlans" class="text-n-slate-11">
        {{ $t('KZ_PRICING.EMPTY') }}
      </p>
      <div v-else class="grid w-full gap-6 sm:grid-cols-2 lg:grid-cols-3">
        <article
          v-for="plan in plans"
          :key="plan.id"
          class="relative flex flex-col gap-4 rounded-2xl bg-n-solid-1 p-6 outline outline-1 -outline-offset-1"
          :class="
            plan.highlighted ? 'outline-n-brand outline-2' : 'outline-n-weak'
          "
        >
          <span
            v-if="plan.highlighted"
            class="absolute -top-3 start-6 rounded-full bg-n-brand px-3 py-0.5 text-xs font-medium text-white"
          >
            {{ $t('KZ_PRICING.POPULAR') }}
          </span>
          <div class="flex flex-col gap-1">
            <h2 class="m-0 text-xl font-semibold text-n-slate-12">
              {{ plan.name }}
            </h2>
            <p v-if="plan.description" class="m-0 text-sm text-n-slate-11">
              {{ plan.description }}
            </p>
          </div>
          <p class="m-0 text-3xl font-semibold text-n-slate-12">
            {{ formatPlanPrice(plan.price_cents) }}
            <span class="text-sm font-normal text-n-slate-11">
              {{ $t('KZ_PRICING.PER_MONTH') }}
            </span>
          </p>
          <ul class="m-0 flex flex-col gap-2 p-0 text-sm text-n-slate-12">
            <li class="flex items-center gap-2">
              <span class="i-lucide-users size-4 text-n-teal-11" />
              {{
                plan.agents_limit
                  ? $t('KZ_PRICING.AGENTS', { count: plan.agents_limit })
                  : $t('KZ_PRICING.AGENTS_UNLIMITED')
              }}
            </li>
            <li class="flex items-center gap-2">
              <span class="i-lucide-message-circle size-4 text-n-teal-11" />
              {{
                plan.channels_limit
                  ? $t('KZ_PRICING.CHANNELS', { count: plan.channels_limit })
                  : $t('KZ_PRICING.CHANNELS_UNLIMITED')
              }}
            </li>
            <li v-if="plan.trial_days" class="flex items-center gap-2">
              <span class="i-lucide-gift size-4 text-n-teal-11" />
              {{ $t('KZ_PRICING.TRIAL', { count: plan.trial_days }) }}
            </li>
          </ul>
          <router-link
            v-if="signupEnabled"
            :to="signupRoute(plan)"
            class="mt-auto inline-flex h-10 items-center justify-center rounded-lg bg-n-brand px-4 text-sm font-medium text-white hover:opacity-90"
          >
            {{
              plan.trial_days
                ? $t('KZ_PRICING.START_TRIAL')
                : $t('KZ_PRICING.SUBSCRIBE')
            }}
          </router-link>
        </article>
      </div>

      <router-link :to="{ name: 'login' }" class="text-sm text-n-blue-11">
        {{ $t('KZ_PRICING.HAVE_ACCOUNT') }}
      </router-link>
    </div>
  </main>
</template>
