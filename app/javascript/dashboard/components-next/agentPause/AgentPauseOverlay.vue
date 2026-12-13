<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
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
  isFullPause,
  isTeamPause,
  isStartDialogOpen,
  isSubmitting,
  fetchCurrentPause,
  closeStartDialog,
  startPause,
  finishPause,
} = useAgentPause();

const startDialogRef = ref(null);
const selectedReasonId = ref(null);
// "Outro": the agent writes the reason
const OTHER_REASON = 'other';
const OTHER_REASON_MAX_LENGTH = 60;
const otherReason = ref('');
const isOtherReason = computed(() => selectedReasonId.value === OTHER_REASON);
const isReasonListOpen = ref(false);
const now = ref(Date.now());
const myTeams = useMapGetter('teams/getMyTeams');
const teams = useMapGetter('teams/getTeams');
const pauseAllTeams = ref(true);
const selectedTeamIds = ref([]);

// With a single team there is nothing to choose: the pause is for that team
const hasTeamChoice = computed(() => myTeams.value.length > 1);
const pauseTeamIds = computed(() => {
  if (myTeams.value.length === 1) return [myTeams.value[0].id];
  if (!hasTeamChoice.value || pauseAllTeams.value) return [];
  return selectedTeamIds.value;
});
const canStart = computed(
  () =>
    !!selectedReasonId.value &&
    (!isOtherReason.value || !!otherReason.value.trim()) &&
    (!hasTeamChoice.value || pauseAllTeams.value || pauseTeamIds.value.length)
);
const pausedTeamNames = computed(() =>
  (currentPause.value?.team_ids || [])
    .map(id => teams.value.find(team => team.id === id)?.name)
    .filter(Boolean)
    .join(', ')
);

const toggleTeam = teamId => {
  selectedTeamIds.value = selectedTeamIds.value.includes(teamId)
    ? selectedTeamIds.value.filter(id => id !== teamId)
    : [...selectedTeamIds.value, teamId];
};

const selectedReason = computed(() =>
  pauseReasons.value.find(reason => reason.id === selectedReasonId.value)
);

const chooseReason = reason => {
  selectedReasonId.value = reason.id;
  isReasonListOpen.value = false;
};

const chooseOtherReason = () => {
  selectedReasonId.value = OTHER_REASON;
  isReasonListOpen.value = false;
};

const reasonLabel = computed(() => {
  if (isOtherReason.value) return t('AGENT_PAUSE.START.OTHER');
  return selectedReason.value?.name || t('AGENT_PAUSE.START.PICK_REASON');
});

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
    otherReason.value = '';
    isReasonListOpen.value = false;
    pauseAllTeams.value = true;
    selectedTeamIds.value = [];
    startDialogRef.value?.open();
  } else {
    startDialogRef.value?.close();
  }
});

const handleStart = async () => {
  if (!canStart.value) return;
  try {
    if (isOtherReason.value) {
      await startPause(null, pauseTeamIds.value, otherReason.value.trim());
    } else {
      await startPause(selectedReasonId.value, pauseTeamIds.value);
    }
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
      :disable-confirm-button="!canStart"
      :is-loading="isSubmitting"
      @confirm="handleStart"
      @close="closeStartDialog"
    >
      <div class="flex flex-col gap-1">
        <button
          type="button"
          class="flex items-center justify-between gap-2 px-3 py-2.5 rounded-lg outline outline-1 -outline-offset-1 outline-n-weak hover:outline-n-strong text-start"
          :aria-expanded="isReasonListOpen"
          @click="isReasonListOpen = !isReasonListOpen"
        >
          <span
            class="text-body-main"
            :class="selectedReasonId ? 'text-n-slate-12' : 'text-n-slate-10'"
          >
            {{ reasonLabel }}
          </span>
          <span
            class="i-lucide-chevron-down size-4 text-n-slate-11 transition-transform"
            :class="{ 'rotate-180': isReasonListOpen }"
          />
        </button>
        <ul
          v-if="isReasonListOpen"
          class="flex flex-col m-0 p-1 list-none max-h-60 overflow-y-auto rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
        >
          <li v-for="reason in pauseReasons" :key="reason.id">
            <button
              type="button"
              class="flex justify-between items-center w-full px-3 py-2 rounded-md text-start"
              :class="
                selectedReasonId === reason.id
                  ? 'bg-n-blue-2 text-n-blue-11'
                  : 'hover:bg-n-alpha-1 text-n-slate-12'
              "
              @click="chooseReason(reason)"
            >
              <span class="text-body-main">{{ reason.name }}</span>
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
          </li>
          <li>
            <button
              type="button"
              class="flex items-center w-full px-3 py-2 rounded-md text-start"
              :class="
                isOtherReason
                  ? 'bg-n-blue-2 text-n-blue-11'
                  : 'hover:bg-n-alpha-1 text-n-slate-12'
              "
              @click="chooseOtherReason"
            >
              <span class="text-body-main">
                {{ $t('AGENT_PAUSE.START.OTHER') }}
              </span>
            </button>
          </li>
        </ul>
        <input
          v-if="isOtherReason"
          v-model="otherReason"
          type="text"
          :maxlength="OTHER_REASON_MAX_LENGTH"
          class="!mb-0 mt-1"
          :placeholder="$t('AGENT_PAUSE.START.OTHER_PLACEHOLDER')"
        />

        <p
          v-if="myTeams.length === 1"
          class="mt-3 mb-0 text-body-main text-n-slate-11"
        >
          {{ $t('AGENT_PAUSE.START.SINGLE_TEAM', { team: myTeams[0].name }) }}
        </p>
        <div v-else-if="hasTeamChoice" class="flex flex-col gap-2 mt-3">
          <span class="text-label-small text-n-slate-11">
            {{ $t('AGENT_PAUSE.START.TEAMS') }}
          </span>
          <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
            <button
              v-for="option in [true, false]"
              :key="String(option)"
              type="button"
              class="flex-1 py-1.5 rounded-md text-label-small"
              :class="
                pauseAllTeams === option
                  ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
                  : 'text-n-slate-11 hover:text-n-slate-12'
              "
              @click="pauseAllTeams = option"
            >
              {{
                option
                  ? $t('AGENT_PAUSE.START.ALL_TEAMS')
                  : $t('AGENT_PAUSE.START.SOME_TEAMS')
              }}
            </button>
          </div>
          <div v-if="!pauseAllTeams" class="flex flex-wrap gap-2">
            <button
              v-for="team in myTeams"
              :key="team.id"
              type="button"
              class="flex items-center gap-1.5 px-3 py-1.5 rounded-full text-label-small outline outline-1 -outline-offset-1"
              :class="
                selectedTeamIds.includes(team.id)
                  ? 'bg-n-blue-2 text-n-blue-11 outline-n-blue-7'
                  : 'text-n-slate-12 outline-n-weak hover:outline-n-strong'
              "
              @click="toggleTeam(team.id)"
            >
              <span
                class="size-3.5"
                :class="
                  selectedTeamIds.includes(team.id)
                    ? 'i-lucide-check'
                    : 'i-lucide-plus'
                "
              />
              {{ team.name }}
            </button>
          </div>
        </div>
      </div>
    </Dialog>

    <div
      v-if="isTeamPause"
      class="fixed z-50 bottom-4 end-4 flex items-center gap-3 ps-4 pe-2 py-2 rounded-full bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-amber-7 shadow-lg"
    >
      <span class="i-lucide-coffee size-4 text-n-amber-11" />
      <span class="text-sm text-n-slate-12">
        {{
          $t('AGENT_PAUSE.ACTIVE.TEAM_PAUSE', {
            teams: pausedTeamNames,
            reason: currentPause.reason_name,
          })
        }}
      </span>
      <span
        class="text-sm font-semibold tabular-nums"
        :class="isOverLimit ? 'text-n-ruby-11' : 'text-n-slate-11'"
      >
        {{ elapsedLabel }}
      </span>
      <Button
        :label="$t('AGENT_PAUSE.ACTIVE.END')"
        :is-loading="isSubmitting"
        xs
        @click="handleFinish"
      />
    </div>

    <div
      v-else-if="isFullPause"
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
