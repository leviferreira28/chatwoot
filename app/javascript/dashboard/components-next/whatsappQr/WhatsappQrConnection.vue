<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import WhatsappQrAPI from 'dashboard/api/whatsappQr';
import Button from 'dashboard/components-next/button/Button.vue';

// WhatsApp session of an unofficial inbox: connect shows the QR code to read with the
// phone (WhatsApp > Linked devices) and refreshes it until the session is connected. On
// Zapo the phone can link with an eight-letter code instead (Link with phone number).
const props = defineProps({
  inboxId: {
    type: [Number, String],
    required: true,
  },
  // Number to link with a code, already filled (reconnecting from the banner)
  initialPhone: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['connected']);

const POLL_INTERVAL_MS = 3000;
const STATUS_CLASSES = {
  connected: 'bg-n-teal-9/10 text-n-teal-11',
  connecting: 'bg-n-amber-9/10 text-n-amber-11',
  disconnected: 'bg-n-ruby-9/10 text-n-ruby-11',
  paused: 'bg-n-slate-9/10 text-n-slate-11',
};

const { t } = useI18n();

const state = ref(null);
const isNotUnofficial = ref(false);
const isBusy = ref(false);
const pairingPhone = ref(props.initialPhone);
const pairingCode = ref('');
let pollTimer = null;

const canPairWithCode = computed(() => state.value?.provider === 'zapo');
const formattedPairingCode = computed(() =>
  pairingCode.value.replace(/(.{4})(?=.)/g, '$1-')
);

const status = computed(() => state.value?.status || 'disconnected');
const poweredBy = computed(() => {
  const labels = {
    evolution_api: t('WHATSAPP_QR.POWERED_BY.EVOLUTION_API'),
    zapo: t('WHATSAPP_QR.POWERED_BY.ZAPO'),
  };
  return (
    labels[state.value?.provider] || t('WHATSAPP_QR.POWERED_BY.EVOLUTION_GO')
  );
});
const statusLabels = computed(() => ({
  connected: t('WHATSAPP_QR.STATUS.CONNECTED'),
  connecting: t('WHATSAPP_QR.STATUS.CONNECTING'),
  disconnected: t('WHATSAPP_QR.STATUS.DISCONNECTED'),
  paused: t('WHATSAPP_QR.STATUS.PAUSED'),
}));
// Paused = inbox inactivated: the keys are kept and "Reativar canal" reconnects it
const isPaused = computed(() => status.value === 'paused');

const stopPolling = () => {
  clearTimeout(pollTimer);
  pollTimer = null;
};

const apply = data => {
  const wasConnected = state.value?.status === 'connected';
  state.value = data;
  if (data.status === 'connected' && !wasConnected) emit('connected');
};

const poll = async () => {
  stopPolling();
  try {
    const response = await WhatsappQrAPI.connection(props.inboxId);
    apply(response.data);
  } catch (error) {
    if (error?.response?.status === 404) {
      isNotUnofficial.value = true;
      return;
    }
  }
  if (status.value === 'connecting') {
    pollTimer = setTimeout(poll, POLL_INTERVAL_MS);
  }
};

const run = async request => {
  isBusy.value = true;
  try {
    const response = await request(props.inboxId);
    apply(response.data);
    if (status.value === 'connecting') poll();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('WHATSAPP_QR.ERROR'));
  } finally {
    isBusy.value = false;
  }
};

const connect = () => run(id => WhatsappQrAPI.connect(id));

const requestPairingCode = async () => {
  isBusy.value = true;
  try {
    const response = await WhatsappQrAPI.pairingCode(
      props.inboxId,
      pairingPhone.value.replace(/\D/g, '')
    );
    pairingCode.value = response.data.code;
    poll();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('WHATSAPP_QR.ERROR'));
  } finally {
    isBusy.value = false;
  }
};
const logout = () => run(id => WhatsappQrAPI.logout(id));

onMounted(poll);
onBeforeUnmount(stopPolling);
</script>

<template>
  <div>
    <section
      v-if="!isNotUnofficial"
      class="flex flex-col gap-4 p-4 mb-6 rounded-xl border border-n-weak bg-n-alpha-1"
    >
      <div class="flex flex-wrap items-center justify-between gap-3">
        <div class="flex flex-col gap-0.5">
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('WHATSAPP_QR.TITLE') }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ poweredBy }}
          </span>
        </div>
        <span
          class="px-2 py-1 rounded-md text-label-small"
          :class="STATUS_CLASSES[status]"
        >
          {{
            status === 'connected' && state.phone_number
              ? $t('WHATSAPP_QR.CONNECTED_AS', { phone: state.phone_number })
              : statusLabels[status]
          }}
        </span>
      </div>

      <p
        v-if="state?.hybrid_transport"
        class="mb-0 px-3 py-2 rounded-lg bg-n-brand/10 text-n-brand text-body-main"
      >
        {{ $t('WHATSAPP_QR.HYBRID_TRANSPORT') }}
      </p>

      <div
        v-if="status === 'connecting'"
        class="flex flex-col items-center gap-2"
      >
        <img
          v-if="state.qr_code"
          :src="state.qr_code"
          :alt="$t('WHATSAPP_QR.QR_ALT')"
          class="size-64 rounded-lg bg-white p-2"
        />
        <span v-else class="text-body-main text-n-slate-11">
          {{ $t('WHATSAPP_QR.WAITING_QR') }}
        </span>
        <span class="text-label-small text-n-slate-11 text-center">
          {{ $t('WHATSAPP_QR.SCAN_HINT') }}
        </span>
      </div>

      <span v-if="isPaused" class="text-label-small text-n-slate-11">
        {{ $t('WHATSAPP_QR.PAUSED_HINT') }}
      </span>

      <div
        v-if="canPairWithCode && status !== 'connected' && !isPaused"
        class="flex flex-col gap-2 p-3 rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
      >
        <span class="text-label-small text-n-slate-12">
          {{ $t('WHATSAPP_QR.PAIRING.TITLE') }}
        </span>
        <div class="flex flex-wrap items-center gap-2">
          <input
            v-model="pairingPhone"
            type="tel"
            class="!mb-0 max-w-56"
            :placeholder="$t('WHATSAPP_QR.PAIRING.PHONE_PLACEHOLDER')"
          />
          <Button
            :label="$t('WHATSAPP_QR.PAIRING.REQUEST')"
            icon="i-lucide-key-round"
            :is-loading="isBusy"
            :disabled="!pairingPhone"
            slate
            faded
            sm
            @click="requestPairingCode"
          />
        </div>
        <div v-if="pairingCode" class="flex flex-col gap-1">
          <span
            class="text-2xl font-semibold tracking-[0.3em] text-n-slate-12 tabular-nums"
          >
            {{ formattedPairingCode }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ $t('WHATSAPP_QR.PAIRING.HINT') }}
          </span>
        </div>
      </div>

      <div v-if="!isPaused" class="flex flex-wrap gap-2">
        <Button
          v-if="status !== 'connected'"
          :label="
            status === 'connecting'
              ? $t('WHATSAPP_QR.NEW_QR')
              : $t('WHATSAPP_QR.CONNECT')
          "
          icon="i-lucide-qr-code"
          :is-loading="isBusy"
          sm
          @click="connect"
        />
        <Button
          v-if="status !== 'disconnected'"
          :label="$t('WHATSAPP_QR.LOGOUT')"
          icon="i-lucide-log-out"
          :is-loading="isBusy"
          ruby
          faded
          sm
          @click="logout"
        />
      </div>
    </section>
  </div>
</template>
