<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useEmitter } from 'dashboard/composables/emitter';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import WhatsappQrAlertsAPI from 'dashboard/api/whatsappQrAlerts';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import WhatsappQrConnection from './WhatsappQrConnection.vue';

// Red banner on top of the dashboard while a WhatsApp QR session the agent works is
// disconnected: messages of that number are not arriving. Administrators reconnect from it
// with the pairing code (number already filled) or the QR code, without leaving the page.
const { t } = useI18n();

const lost = ref([]);
const canReconnect = ref(false);
const dialogRef = ref(null);
const reconnecting = ref(null);

const load = async () => {
  try {
    const { data } = await WhatsappQrAlertsAPI.get();
    lost.value = data.payload;
    canReconnect.value = data.can_reconnect;
  } catch {
    lost.value = [];
  }
};

const openReconnect = item => {
  reconnecting.value = item;
  dialogRef.value.open();
};

useEmitter(BUS_EVENTS.WHATSAPP_QR_STATUS_CHANGED, data => {
  const key =
    data.change === 'lost'
      ? 'WHATSAPP_QR_ALERT.TOAST_LOST'
      : 'WHATSAPP_QR_ALERT.TOAST_BACK';
  useAlert(t(key, { inbox: data.inbox_name }));
  if (
    data.change === 'back' &&
    reconnecting.value?.inbox_id === data.inbox_id
  ) {
    dialogRef.value?.close();
  }
  load();
});

onMounted(load);
</script>

<template>
  <div v-if="lost.length" class="flex flex-col">
    <div
      v-for="item in lost"
      :key="item.inbox_id"
      class="flex flex-wrap items-center justify-center gap-x-3 gap-y-1 px-4 py-1.5 bg-n-ruby-9 text-white text-label-small"
    >
      <span class="i-lucide-wifi-off size-4 shrink-0" />
      <span>
        {{
          $t('WHATSAPP_QR_ALERT.BANNER', {
            inbox: item.inbox_name,
            phone: item.phone_number || '',
          })
        }}
      </span>
      <Button
        v-if="canReconnect"
        :label="$t('WHATSAPP_QR_ALERT.RECONNECT')"
        icon="i-lucide-plug-zap"
        slate
        xs
        @click="openReconnect(item)"
      />
      <span v-else class="opacity-90">
        {{ $t('WHATSAPP_QR_ALERT.ASK_ADMIN') }}
      </span>
    </div>

    <Dialog
      ref="dialogRef"
      :title="
        $t('WHATSAPP_QR_ALERT.DIALOG_TITLE', {
          inbox: reconnecting?.inbox_name || '',
        })
      "
      :description="$t('WHATSAPP_QR_ALERT.DIALOG_DESCRIPTION')"
      :show-confirm-button="false"
      width="2xl"
      overflow-y-auto
    >
      <WhatsappQrConnection
        v-if="reconnecting"
        :key="reconnecting.inbox_id"
        :inbox-id="reconnecting.inbox_id"
        :initial-phone="reconnecting.phone_number || ''"
      />
    </Dialog>
  </div>
</template>
