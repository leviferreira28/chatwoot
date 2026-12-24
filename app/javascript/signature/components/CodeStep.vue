<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import api from '../api';
import { CODE_LENGTH, RESEND_SECONDS } from '../constants';

// One confirmation code (WhatsApp or e-mail): sent as the step opens (unless one went out a
// moment ago), typed in six boxes (the phone may offer it from the message) and checked as soon
// as the sixth digit comes. Emits verified with the contract's new state.
const props = defineProps({
  code: { type: Object, required: true },
});
const emit = defineEmits(['verified']);

const { t } = useI18n();

const digits = ref('');
const input = ref(null);
const isBusy = ref(false);
const message = ref('');
const errorMessage = ref('');
const resendIn = ref(0);
let timer = null;

const title = computed(() =>
  props.code.channel === 'email'
    ? t('SIGNATURE.CODE_TITLE_EMAIL', { to: props.code.to })
    : t('SIGNATURE.CODE_TITLE_WHATSAPP', { end: props.code.to })
);
const boxes = computed(() =>
  Array.from({ length: CODE_LENGTH }, (_, index) => digits.value[index] || '')
);

const errorOf = error => error?.response?.data?.error || t('SIGNATURE.ERROR');

const countdown = seconds => {
  resendIn.value = seconds;
  clearInterval(timer);
  timer = setInterval(() => {
    resendIn.value -= 1;
    if (resendIn.value <= 0) clearInterval(timer);
  }, 1000);
};

const send = async () => {
  isBusy.value = true;
  errorMessage.value = '';
  message.value = t('SIGNATURE.CODE_SENDING');
  try {
    await api.sendCode(props.code.channel);
    message.value = t('SIGNATURE.CODE_SENT');
    countdown(RESEND_SECONDS);
  } catch (error) {
    message.value = '';
    errorMessage.value = errorOf(error);
  } finally {
    isBusy.value = false;
  }
};

const verify = async () => {
  isBusy.value = true;
  errorMessage.value = '';
  try {
    const { data } = await api.verifyCode(props.code.channel, digits.value);
    emit('verified', data);
  } catch (error) {
    errorMessage.value = errorOf(error);
    digits.value = '';
    input.value?.focus();
  } finally {
    isBusy.value = false;
  }
};

const onInput = event => {
  digits.value = event.target.value.replace(/\D/g, '').slice(0, CODE_LENGTH);
  event.target.value = digits.value;
  if (digits.value.length === CODE_LENGTH) verify();
};

onMounted(async () => {
  const sentAgo = props.code.sent_at
    ? (Date.now() - new Date(props.code.sent_at).getTime()) / 1000
    : Infinity;
  if (sentAgo < RESEND_SECONDS) {
    countdown(Math.ceil(RESEND_SECONDS - sentAgo));
  } else {
    await send();
  }
  await nextTick();
  input.value?.focus();
});

onBeforeUnmount(() => clearInterval(timer));
</script>

<template>
  <div class="flex flex-col items-center gap-6 text-center">
    <span
      class="size-12"
      :class="
        code.channel === 'email'
          ? 'i-lucide-mail text-n-slate-11'
          : 'i-lucide-message-circle text-kzsign dark:text-kzsign-dark'
      "
    />
    <p class="mb-0 text-lg font-medium text-n-slate-12">{{ title }}</p>

    <label class="relative w-full max-w-sm">
      <input
        ref="input"
        :value="digits"
        type="text"
        inputmode="numeric"
        autocomplete="one-time-code"
        :maxlength="CODE_LENGTH"
        :disabled="isBusy"
        class="absolute inset-0 w-full h-full opacity-0"
        :aria-label="title"
        @input="onInput"
      />
      <span class="grid grid-cols-6 gap-2 pointer-events-none">
        <span
          v-for="(digit, index) in boxes"
          :key="index"
          class="flex items-center justify-center h-14 rounded-xl text-2xl font-semibold bg-n-alpha-1 text-n-slate-12 outline"
          :class="
            index === digits.length
              ? 'outline-2 outline-kzsign'
              : 'outline-1 outline-n-weak'
          "
        >
          {{ digit }}
        </span>
      </span>
    </label>

    <p v-if="errorMessage" class="mb-0 text-body-main text-n-ruby-11">
      {{ errorMessage }}
    </p>
    <p v-else-if="message" class="mb-0 text-label-small text-n-slate-11">
      {{ message }}
    </p>

    <button
      type="button"
      class="text-body-main font-medium text-kzsign dark:text-kzsign-dark disabled:text-n-slate-10"
      :disabled="isBusy || resendIn > 0"
      @click="send"
    >
      {{
        resendIn > 0
          ? $t('SIGNATURE.RESEND_IN', { seconds: resendIn })
          : $t('SIGNATURE.RESEND')
      }}
    </button>
  </div>
</template>
