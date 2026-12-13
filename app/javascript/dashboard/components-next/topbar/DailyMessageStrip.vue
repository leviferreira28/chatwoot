<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAccount } from 'dashboard/composables/useAccount';
import { dailyMessageKey } from 'dashboard/helper/dailyMessage';

// "Mensagem do dia" in a thin strip under the top bar, for everyone. Long text is cut to one
// line: hover shows it whole, a tap opens it in up to three lines. The ✕ hides it until the
// next day in this browser. The account can turn it off (Configuração › Conta).
const HIDDEN_KEY = 'kz_daily_message_hidden_on';

const { t, te } = useI18n();
const { currentAccount } = useAccount();

const today = new Date().toDateString();
const readHiddenDay = () => {
  try {
    return localStorage.getItem(HIDDEN_KEY);
  } catch {
    return null;
  }
};
const hiddenOn = ref(readHiddenDay());
const isExpanded = ref(false);

const key = dailyMessageKey();
const message = computed(() => {
  const text = t(`DAILY_MESSAGE.MESSAGES.${key}.TEXT`);
  const sourceKey = `DAILY_MESSAGE.MESSAGES.${key}.SOURCE`;
  return te(sourceKey) ? `${text} (${t(sourceKey)})` : text;
});

const isVisible = computed(
  () =>
    currentAccount.value?.settings?.daily_message_enabled !== false &&
    hiddenOn.value !== today
);

const hideForToday = () => {
  hiddenOn.value = today;
  try {
    localStorage.setItem(HIDDEN_KEY, today);
  } catch {
    // Storage blocked: hidden only until the page reloads
  }
};
</script>

<template>
  <div
    v-if="isVisible"
    class="flex flex-shrink-0 items-start gap-2 px-3 py-1 border-b border-n-weak bg-n-amber-9/10"
  >
    <span class="i-lucide-sun size-3.5 flex-shrink-0 mt-0.5 text-n-amber-11" />
    <button
      type="button"
      :title="message"
      class="flex-1 min-w-0 text-xs text-start md:text-center text-n-slate-12"
      :class="isExpanded ? 'line-clamp-3' : 'truncate'"
      @click="isExpanded = !isExpanded"
    >
      {{ message }}
    </button>
    <button
      v-tooltip.bottom="$t('DAILY_MESSAGE.HIDE_TODAY')"
      type="button"
      class="grid flex-shrink-0 place-content-center size-5 rounded text-n-slate-11 hover:text-n-slate-12 hover:bg-n-alpha-2"
      :aria-label="$t('DAILY_MESSAGE.HIDE_TODAY')"
      @click="hideForToday"
    >
      <span class="i-lucide-x size-3.5" />
    </button>
  </div>
</template>
