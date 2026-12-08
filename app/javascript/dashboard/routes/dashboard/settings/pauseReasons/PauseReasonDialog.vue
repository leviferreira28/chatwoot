<script setup>
import { computed, ref } from 'vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';

const props = defineProps({
  isSaving: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['save']);

const dialogRef = ref(null);
const reasonId = ref(null);
const name = ref('');
const maxDurationMinutes = ref('');

const isEditing = computed(() => !!reasonId.value);
const isMaxDurationValid = computed(
  () =>
    maxDurationMinutes.value === '' ||
    maxDurationMinutes.value === null ||
    Number(maxDurationMinutes.value) >= 1
);
const canSave = computed(
  () => !!name.value.trim() && isMaxDurationValid.value && !props.isSaving
);

const open = (reason = null) => {
  reasonId.value = reason?.id || null;
  name.value = reason?.name || '';
  maxDurationMinutes.value = reason?.max_duration_minutes || '';
  dialogRef.value.open();
};

const close = () => {
  dialogRef.value.close();
};

const handleConfirm = () => {
  if (!canSave.value) return;
  emit('save', {
    id: reasonId.value,
    name: name.value.trim(),
    max_duration_minutes: maxDurationMinutes.value
      ? Number(maxDurationMinutes.value)
      : null,
  });
};

defineExpose({ open, close });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="
      isEditing
        ? $t('AGENT_PAUSE.REASONS.EDIT')
        : $t('AGENT_PAUSE.REASONS.ADD')
    "
    :confirm-button-label="$t('AGENT_PAUSE.REASONS.SAVE')"
    :disable-confirm-button="!canSave"
    :is-loading="isSaving"
    @confirm="handleConfirm"
  >
    <div class="grid gap-4">
      <Input v-model="name" :label="$t('AGENT_PAUSE.REASONS.NAME')" />
      <Input
        v-model="maxDurationMinutes"
        type="number"
        min="1"
        :label="$t('AGENT_PAUSE.REASONS.MAX_DURATION')"
        :message="$t('AGENT_PAUSE.REASONS.MAX_DURATION_HELP')"
      />
    </div>
  </Dialog>
</template>
