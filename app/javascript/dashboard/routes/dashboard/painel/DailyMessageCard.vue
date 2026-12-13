<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { dailyMessageKey } from 'dashboard/helper/dailyMessage';

// "Mensagem do dia" on the home page: a short motivational message or a Bible verse, the same
// for everyone each day. The account can turn it off (Configurações > Conta).
const { t, te } = useI18n();

const key = dailyMessageKey();
const text = computed(() => t(`DAILY_MESSAGE.MESSAGES.${key}.TEXT`));
const source = computed(() =>
  te(`DAILY_MESSAGE.MESSAGES.${key}.SOURCE`)
    ? t(`DAILY_MESSAGE.MESSAGES.${key}.SOURCE`)
    : ''
);
</script>

<template>
  <div
    class="flex items-start gap-3 px-5 py-4 rounded-2xl bg-n-amber-9/10 outline outline-1 -outline-offset-1 outline-n-amber-9/20"
  >
    <span class="i-lucide-sun size-5 flex-shrink-0 mt-0.5 text-n-amber-11" />
    <div class="flex flex-col gap-1 min-w-0">
      <span class="text-label-small font-medium text-n-amber-11">
        {{ $t('DAILY_MESSAGE.TITLE') }}
      </span>
      <p class="mb-0 text-body-main text-n-slate-12">
        {{ text }}
        <span v-if="source" class="text-n-slate-11">({{ source }})</span>
      </p>
    </div>
  </div>
</template>
