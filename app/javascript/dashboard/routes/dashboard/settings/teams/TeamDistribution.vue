<script setup>
import { computed, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// How the team's queue is distributed: on or off, and the rules that apply to every
// conversation of the team, whatever the channel it came from.
const DISTRIBUTION_MODES = {
  ROUND_ROBIN: 'round_robin',
  SCORE: 'score',
  LEAST_BUSY: 'least_busy',
  BALANCED: 'balanced',
  WEIGHTED: 'weighted',
};

const { t } = useI18n();
const route = useRoute();
const store = useStore();
const teams = useMapGetter('teams/getTeams');

const team = computed(() =>
  teams.value.find(item => item.id === Number(route.params.teamId))
);

// As in Opa! Suite, each team turns its own distribution on or off
const allowAutoAssign = ref(true);
const distributionMode = ref(DISTRIBUTION_MODES.ROUND_ROBIN);
const maxAssignmentLimit = ref('');
const responseTimeoutMinutes = ref('');
const acceptTimeoutOnTransfer = ref(false);
const consecutiveAssignmentLimit = ref('');
const isSaving = ref(false);

const modeOptions = computed(() =>
  Object.entries(DISTRIBUTION_MODES).map(([key, value]) => ({
    value,
    label: t(`INBOX_MGMT.AUTO_ASSIGNMENT.DISTRIBUTION_MODE.${key}`),
  }))
);

const modeHelp = computed(() => {
  const key = Object.keys(DISTRIBUTION_MODES).find(
    modeKey => DISTRIBUTION_MODES[modeKey] === distributionMode.value
  );
  return t(`INBOX_MGMT.AUTO_ASSIGNMENT.DISTRIBUTION_MODE.HELP.${key}`);
});

const isPositiveOrBlank = value =>
  value === '' || value === null || Number(value) >= 1;

const hasInvalidNumber = computed(
  () =>
    ![
      maxAssignmentLimit.value,
      responseTimeoutMinutes.value,
      consecutiveAssignmentLimit.value,
    ].every(isPositiveOrBlank)
);

const toNumberOrNull = value =>
  value === '' || value === null ? null : Number(value);

const loadTeam = value => {
  if (!value) return;
  const config = value.distribution_config || {};
  allowAutoAssign.value = value.allow_auto_assign !== false;
  distributionMode.value =
    config.distribution_mode || DISTRIBUTION_MODES.ROUND_ROBIN;
  maxAssignmentLimit.value = config.max_assignment_limit ?? '';
  responseTimeoutMinutes.value = config.response_timeout_minutes ?? '';
  acceptTimeoutOnTransfer.value = config.accept_timeout_on_transfer === true;
  consecutiveAssignmentLimit.value = config.consecutive_assignment_limit ?? '';
};

watch(team, loadTeam, { immediate: true });

const save = async () => {
  if (hasInvalidNumber.value) {
    useAlert(t('TEAM_DISTRIBUTION.INVALID_NUMBER'));
    return;
  }
  isSaving.value = true;
  try {
    await store.dispatch('teams/update', {
      id: team.value.id,
      allow_auto_assign: allowAutoAssign.value,
      distribution_config: {
        distribution_mode: distributionMode.value,
        max_assignment_limit: toNumberOrNull(maxAssignmentLimit.value),
        response_timeout_minutes: toNumberOrNull(responseTimeoutMinutes.value),
        accept_timeout_on_transfer: acceptTimeoutOnTransfer.value,
        consecutive_assignment_limit: toNumberOrNull(
          consecutiveAssignmentLimit.value
        ),
      },
    });
    useAlert(t('TEAM_DISTRIBUTION.SAVED'));
  } catch (error) {
    useAlert(t('TEAM_DISTRIBUTION.SAVE_ERROR'));
  } finally {
    isSaving.value = false;
  }
};

onMounted(() => {
  if (!team.value) store.dispatch('teams/get');
});
</script>

<template>
  <SettingsLayout :is-loading="!team">
    <template #header>
      <BaseSettingsHeader
        :title="$t('TEAM_DISTRIBUTION.HEADER', { team: team?.name })"
        :description="$t('TEAM_DISTRIBUTION.DESCRIPTION')"
        :back-button-label="$t('TEAM_DISTRIBUTION.BACK')"
        feature-name="team_management"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-6 max-w-2xl">
        <div
          class="flex items-start justify-between gap-4 p-4 rounded-xl outline outline-1 outline-n-weak"
        >
          <div class="flex flex-col gap-1">
            <span
              class="flex items-center gap-1 text-body-main font-medium text-n-slate-12"
            >
              {{ $t('TEAM_DISTRIBUTION.ENABLED') }}
              <HelpTip
                :title="$t('TEAM_DISTRIBUTION.ENABLED')"
                :text="$t('TEAM_DISTRIBUTION.HELP.ENABLED')"
              />
            </span>
            <span class="text-label-small text-n-slate-11">
              {{
                allowAutoAssign
                  ? $t('TEAM_DISTRIBUTION.ENABLED_ON')
                  : $t('TEAM_DISTRIBUTION.ENABLED_OFF')
              }}
            </span>
          </div>
          <Switch v-model="allowAutoAssign" />
        </div>
        <div class="flex flex-col gap-1">
          <span
            class="flex items-center gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('INBOX_MGMT.AUTO_ASSIGNMENT.DISTRIBUTION_MODE.LABEL') }}
            <HelpTip
              :title="$t('TEAM_DISTRIBUTION.HELP.MODE.TITLE')"
              :text="$t('TEAM_DISTRIBUTION.HELP.MODE.TEXT')"
            />
          </span>
          <Select v-model="distributionMode" :options="modeOptions" />
          <p class="mb-0 text-label-small text-n-slate-11">{{ modeHelp }}</p>
        </div>

        <div class="flex flex-col gap-1">
          <span
            class="flex items-center gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('TEAM_DISTRIBUTION.LIMIT') }}
            <HelpTip
              :title="$t('TEAM_DISTRIBUTION.HELP.LIMIT.TITLE')"
              :text="$t('TEAM_DISTRIBUTION.HELP.LIMIT.TEXT')"
            />
          </span>
          <input
            v-model="maxAssignmentLimit"
            type="number"
            min="1"
            class="!mb-0 w-40"
            :placeholder="$t('TEAM_DISTRIBUTION.NO_LIMIT')"
          />
        </div>

        <div class="flex flex-col gap-1">
          <span
            class="flex items-center gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('INBOX_MGMT.AUTO_ASSIGNMENT.RESPONSE_TIMEOUT') }}
            <HelpTip
              :title="$t('TEAM_DISTRIBUTION.HELP.TIMEOUT.TITLE')"
              :text="$t('INBOX_MGMT.AUTO_ASSIGNMENT.RESPONSE_TIMEOUT_SUB_TEXT')"
            />
          </span>
          <input
            v-model="responseTimeoutMinutes"
            type="number"
            min="1"
            class="!mb-0 w-40"
            :placeholder="$t('TEAM_DISTRIBUTION.NO_LIMIT')"
          />
          <label
            class="flex items-center gap-2 mt-1 text-body-main text-n-slate-12"
          >
            <input
              v-model="acceptTimeoutOnTransfer"
              type="checkbox"
              class="!m-0"
            />
            {{ $t('INBOX_MGMT.AUTO_ASSIGNMENT.TIMEOUT_ON_TRANSFER') }}
          </label>
        </div>

        <div class="flex flex-col gap-1">
          <span
            class="flex items-center gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('INBOX_MGMT.AUTO_ASSIGNMENT.CONSECUTIVE_ASSIGNMENT_LIMIT') }}
            <HelpTip
              :title="$t('TEAM_DISTRIBUTION.HELP.CONSECUTIVE.TITLE')"
              :text="
                $t(
                  'INBOX_MGMT.AUTO_ASSIGNMENT.CONSECUTIVE_ASSIGNMENT_LIMIT_SUB_TEXT'
                )
              "
            />
          </span>
          <input
            v-model="consecutiveAssignmentLimit"
            type="number"
            min="1"
            class="!mb-0 w-40"
            :placeholder="$t('TEAM_DISTRIBUTION.NO_LIMIT')"
          />
        </div>

        <Button
          :label="$t('TEAM_DISTRIBUTION.SAVE')"
          :is-loading="isSaving"
          :disabled="hasInvalidNumber"
          class="self-start"
          @click="save"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
