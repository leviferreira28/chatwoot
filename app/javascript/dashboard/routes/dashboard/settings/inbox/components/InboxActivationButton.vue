<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import InboxActivationAPI from 'dashboard/api/inboxActivation';
import NextButton from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// "Inativar canal" / "Reativar canal" in the inbox settings: inactive inboxes send nothing
// (history stays); a WhatsApp QR session is paused keeping its keys, so reactivating
// reconnects without the QR code.
const props = defineProps({
  inbox: {
    type: Object,
    required: true,
  },
});

const { t } = useI18n();
const store = useStore();
const dialogRef = ref(null);
const isSaving = ref(false);

const isInactive = computed(() => Boolean(props.inbox.inactive_at));
const isQrInbox = computed(() => props.inbox.whatsapp_qr_provider === 'zapo');

const toggle = async () => {
  isSaving.value = true;
  try {
    await InboxActivationAPI.update(props.inbox.id, isInactive.value);
    await store.dispatch('inboxes/get');
    useAlert(
      isInactive.value
        ? t('INBOX_ACTIVATION.INACTIVATED')
        : t('INBOX_ACTIVATION.REACTIVATED')
    );
    dialogRef.value.close();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('INBOX_ACTIVATION.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <NextButton
    :label="
      isInactive
        ? $t('INBOX_ACTIVATION.REACTIVATE')
        : $t('INBOX_ACTIVATION.INACTIVATE')
    "
    :icon="isInactive ? 'i-lucide-power' : 'i-lucide-power-off'"
    :color="isInactive ? 'teal' : 'ruby'"
    faded
    sm
    @click="dialogRef.open()"
  />
  <Dialog
    ref="dialogRef"
    :title="
      isInactive
        ? $t('INBOX_ACTIVATION.REACTIVATE_TITLE', { name: inbox.name })
        : $t('INBOX_ACTIVATION.INACTIVATE_TITLE', { name: inbox.name })
    "
    :description="
      isInactive
        ? $t('INBOX_ACTIVATION.REACTIVATE_TEXT')
        : $t(
            isQrInbox
              ? 'INBOX_ACTIVATION.INACTIVATE_TEXT_QR'
              : 'INBOX_ACTIVATION.INACTIVATE_TEXT'
          )
    "
    :confirm-button-label="
      isInactive
        ? $t('INBOX_ACTIVATION.REACTIVATE')
        : $t('INBOX_ACTIVATION.INACTIVATE')
    "
    :is-loading="isSaving"
    @confirm="toggle"
  />
</template>
