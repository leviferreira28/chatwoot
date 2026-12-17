<script setup>
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useEmitter } from 'dashboard/composables/emitter';
import { BUS_EVENTS } from 'shared/constants/busEvents';

// Anywhere in the dashboard: tells whoever created a template when Meta approves or rejects it
const { t } = useI18n();

const MESSAGES = {
  APPROVED: 'TEMPLATE_EDITOR.TOAST.APPROVED',
  REJECTED: 'TEMPLATE_EDITOR.TOAST.REJECTED',
};

useEmitter(BUS_EVENTS.TEMPLATE_STATUS_CHANGED, data => {
  const key = MESSAGES[data.status] || 'TEMPLATE_EDITOR.TOAST.CHANGED';
  useAlert(t(key, { name: data.name, status: data.status }));
});
</script>

<template>
  <span class="hidden" />
</template>
