<script setup>
import { useRouter } from 'vue-router';
import { useAdmin } from 'dashboard/composables/useAdmin';
import Button from 'dashboard/components-next/button/Button.vue';

// "Auditar": opens Auditoria › Alterações with the history of this one record (who
// created, changed or deleted it, when and from which IP). Administrators only.
const props = defineProps({
  // Model name as the audit stores it: Team, Label, CannedResponse, AutomationRule, Macro
  recordType: { type: String, required: true },
  recordId: { type: Number, required: true },
  recordLabel: { type: String, default: '' },
  // Icon only, for table rows
  compact: { type: Boolean, default: false },
});

const router = useRouter();
const { isAdmin } = useAdmin();

const openHistory = () => {
  router.push({
    name: 'kz_audit_index',
    query: {
      record_type: props.recordType,
      record_id: props.recordId,
      record_label: props.recordLabel || undefined,
    },
  });
};
</script>

<template>
  <Button
    v-if="isAdmin"
    v-tooltip.top="compact ? $t('KZ_AUDIT.RECORD_BUTTON') : null"
    :label="compact ? undefined : $t('KZ_AUDIT.RECORD_BUTTON')"
    icon="i-lucide-history"
    slate
    :faded="!compact"
    :ghost="compact"
    xs
    @click="openHistory"
  />
</template>
