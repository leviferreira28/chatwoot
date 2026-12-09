<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useAgentPause } from 'dashboard/composables/useAgentPause';
import {
  PAUSE_STATUS_POLL_INTERVAL_MS,
  PAUSE_CLOCK_TICK_MS,
  elapsedPauseSeconds,
  isPauseOverLimit,
} from 'dashboard/helper/agentPause';
import { formatDuration } from 'dashboard/helper/reportExport';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

const { t } = useI18n();
const {
  currentPause,
  pauseReasons,
  isPaused,
  isStartDialogOpen,
  isSubmitting,
  fetchCurrentPause,
  closeStartDialog,
  startPause,
  finishPause,
} = useAgentPause();

const startDialogRef = ref(null);
const selectedReasonId = ref(null);
const now = ref(Date.now());

const elapsedLabel = computed(() =>
  currentPause.value
    ? formatDuration(elapsedPauseSeconds(currentPause.value, now.value))
    : ''
);
const isOverLimit = computed(
  () => !!currentPause.value && isPauseOverLimit(currentPause.value, now.value)
);

useIntervalFn(() => {
  now.value = Date.now();
}, PAUSE_CLOCK_TICK_MS);

// A supervisor can end the pause from the report, so keep the local state in sync
useIntervalFn(() => {
  fetchCurrentPause().catch(() => {});
}, PAUSE_STATUS_POLL_INTERVAL_MS);

watch(isStartDialogOpen, isOpen => {
  if (isOpen) {
    selectedReasonId.value = null;
    startDialogRef.value?.open();
  } else {
    startDialogRef.value?.close();
  }
});

const handleStart = async () => {
  if (!selectedReasonId.value) return;
  try {
    await startPause(selectedReasonId.value);
  } catch (error) {
    useAlert(error?.response?.data?.error || t('AGENT_PAUSE.START.ERROR'));
  }
};

const handleFinish = async () => {
  try {
    await finishPause();
  } catch (error) {
    useAlert(t('AGENT_PAUSE.ACTIVE.END_ERROR'));
  }
};

onMounted(() => {
  fetchCurrentPause().catch(() => {});
});
</script>

<template>
  <div>
    <Dialog
      ref="startDialogRef"
      :title="$t('AGENT_PAUSE.START.TITLE')"
      :description="$t('AGENT_PAUSE.START.DESCRIPTION')"
      :confirm-button-label="$t('AGENT_PAUSE.START.CONFIRM')"
      :disable-confirm-button="!selectedReasonId"
      :is-loading="isSubmitting"
      @confirm="handleStart"
      @close="closeStartDialog"
    >
      <p v-if="!pauseReasons.length" class="text-body-main text-n-slate-11">
        {{ $t('AGENT_PAUSE.START.NO_REASONS') }}
      </p>
      <div v-else class="grid gap-2">
        <button
          v-for="reason in pauseReasons"
          :key="reason.id"
          type="button"
          class="flex justify-between items-center px-3 py-2.5 rounded-lg outline outline-1 -outline-offset-1 text-start"
          :class="
            selectedReasonId === reason.id
              ? 'outline-n-blue-9 bg-n-blue-2'
              : 'outline-n-weak hover:outline-n-strong'
          "
          @click="selectedReasonId = reason.id"
        >
          <span class="text-body-main text-n-slate-12">{{ reason.name }}</span>
          <span
            v-if="reason.max_duration_minutes"
            class="text-label-small text-n-slate-11"
          >
            {{
              $t('AGENT_PAUSE.START.LIMIT', {
                minutes: reason.max_duration_minutes,
              })
            }}
          </span>
        </button>
      </div>
    </Dialog>

    <div
      v-if="isPaused"
      class="fixed inset-0 z-50 flex items-center justify-center bg-modal-backdrop-light dark:bg-modal-backdrop-dark"
    >
      <div
        class="flex flex-col items-center gap-4 p-8 w-full max-w-sm rounded-2xl bg-n-surface-1 outline outline-1 -outline-offset-1 outline-n-weak shadow-lg"
      >
        <span class="i-lucide-coffee size-10 text-n-amber-9" />
        <h2 class="text-heading-1 text-n-slate-12">
          {{ $t('AGENT_PAUSE.ACTIVE.TITLE') }}
        </h2>
        <p class="text-body-main text-n-slate-11">
          {{
            $t('AGENT_PAUSE.ACTIVE.REASON', {
              reason: currentPause.reason_name,
            })
          }}
        </p>
        <span
          class="text-4xl font-semibold tabular-nums"
          :class="isOverLimit ? 'text-n-ruby-9' : 'text-n-slate-12'"
        >
          {{ elapsedLabel }}
        </span>
        <p
          v-if="currentPause.max_duration_minutes"
          class="text-label-small"
          :class="isOverLimit ? 'text-n-ruby-11' : 'text-n-slate-11'"
        >
          {{
            isOverLimit
              ? $t('AGENT_PAUSE.ACTIVE.EXCEEDED')
              : $t('AGENT_PAUSE.ACTIVE.LIMIT', {
                  minutes: currentPause.max_duration_minutes,
                })
          }}
        </p>
        <Button
          :label="$t('AGENT_PAUSE.ACTIVE.END')"
          :is-loading="isSubmitting"
          class="w-full justify-center"
          @click="handleFinish"
        />
      </div>
    </div>
  </div>
</template>
