<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import SupervisionAgentsAPI from 'dashboard/api/supervisionAgents';
import AgentPausesAPI from 'dashboard/api/agentPauses';
import BulkActionsAPI from 'dashboard/api/bulkActions';
import { dynamicTime } from 'shared/helpers/timeHelper';
import {
  AGENT_STATES,
  LONG_WAIT_MINUTES,
  buildAgentRows,
  countAgentStates,
  formatSeconds,
  isPauseExceeded,
  pauseMinutes,
  waitingMinutes,
} from 'dashboard/helper/supervision';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import TransferDialog from './TransferDialog.vue';

// Live view of the team: presence and pauses, the load of each agent and today's
// numbers. The supervisor ends pauses, takes over or moves an agent's conversations,
// one by one or all at once.
const props = defineProps({
  conversations: {
    type: Array,
    required: true,
  },
  now: {
    type: Number,
    required: true,
  },
  // Agents of the team picked in the filter; null shows everyone
  teamMemberIds: {
    type: Array,
    default: null,
  },
});

const emit = defineEmits(['selectConversation', 'changed']);

const DETAILS_REFRESH_MS = 15000;
const STATE_CLASSES = {
  [AGENT_STATES.PAUSED]: 'bg-n-amber-9/10 text-n-amber-11',
  [AGENT_STATES.ONLINE]: 'bg-n-teal-9/10 text-n-teal-11',
  [AGENT_STATES.BUSY]: 'bg-n-ruby-9/10 text-n-ruby-11',
  [AGENT_STATES.OFFLINE]: 'bg-n-alpha-2 text-n-slate-11',
};

const { t } = useI18n();
const agents = useMapGetter('agents/getAgents');
const teams = useMapGetter('teams/getTeams');
const currentUserId = useMapGetter('getCurrentUserID');

const details = ref({});
const expandedId = ref(null);
const busyAction = ref('');
const transferDialogRef = ref(null);

const stateLabels = computed(() => ({
  [AGENT_STATES.PAUSED]: t('SUPERVISION.AGENTS.STATES.PAUSED'),
  [AGENT_STATES.ONLINE]: t('SUPERVISION.AGENTS.STATES.ONLINE'),
  [AGENT_STATES.BUSY]: t('SUPERVISION.AGENTS.STATES.BUSY'),
  [AGENT_STATES.OFFLINE]: t('SUPERVISION.AGENTS.STATES.OFFLINE'),
}));

const allRows = computed(() =>
  buildAgentRows({
    agents: agents.value,
    conversations: props.conversations,
    details: details.value,
    nowMs: props.now,
  })
);
const rows = computed(() =>
  props.teamMemberIds
    ? allRows.value.filter(row => props.teamMemberIds.includes(row.id))
    : allRows.value
);
const counts = computed(() => countAgentStates(rows.value));
const exceededPauses = computed(
  () => rows.value.filter(row => isPauseExceeded(row.pause, props.now)).length
);

const conversationsOf = agentId =>
  props.conversations.filter(
    conversation => conversation.meta?.assignee?.id === agentId
  );

const loadDetails = async () => {
  try {
    const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
    const response = await SupervisionAgentsAPI.today(timezone);
    details.value = Object.fromEntries(
      response.data.payload.map(detail => [detail.id, detail])
    );
  } catch (error) {
    // The next tick retries; presence and load still show
  }
};

const runAction = async (key, action, successMessage, errorMessage) => {
  busyAction.value = key;
  try {
    await action();
    useAlert(successMessage);
    emit('changed');
    loadDetails();
  } catch (error) {
    useAlert(errorMessage);
  } finally {
    busyAction.value = '';
  }
};

const takeOver = (ids, key) =>
  runAction(
    key,
    () =>
      BulkActionsAPI.create({
        type: 'Conversation',
        ids,
        fields: { assignee_id: currentUserId.value },
      }),
    t('SUPERVISION.AGENTS.TAKEN_OVER', { count: ids.length }),
    t('SUPERVISION.ASSIGN_ERROR')
  );

const endPause = row =>
  runAction(
    `pause-${row.id}`,
    () => AgentPausesAPI.finish(row.pause.id),
    t('SUPERVISION.AGENTS.PAUSE_ENDED', { name: row.name }),
    t('SUPERVISION.AGENTS.PAUSE_END_ERROR')
  );

const openTransfer = (ids, fromAgentId = null) => {
  transferDialogRef.value.open({ ids, fromAgentId });
};

const toggleExpanded = agentId => {
  expandedId.value = expandedId.value === agentId ? null : agentId;
};

const lastActivity = row =>
  row.lastActivityAt
    ? dynamicTime(row.lastActivityAt)
    : t('SUPERVISION.AGENTS.NONE');

useIntervalFn(loadDetails, DETAILS_REFRESH_MS);
onMounted(loadDetails);
</script>

<template>
  <div class="flex flex-col flex-1 min-h-0">
    <div
      class="flex flex-wrap items-center gap-2 px-4 py-3 border-b border-n-weak"
    >
      <span
        v-for="state in Object.values(AGENT_STATES)"
        :key="state"
        class="px-2.5 py-1 rounded-lg text-label-small"
        :class="STATE_CLASSES[state]"
      >
        {{
          $t('SUPERVISION.AGENTS.STATE_COUNT', {
            count: counts[state],
            state: stateLabels[state],
          })
        }}
      </span>
      <span
        v-if="exceededPauses"
        class="px-2.5 py-1 rounded-lg text-label-small bg-n-ruby-9 text-white"
      >
        {{ $t('SUPERVISION.AGENTS.EXCEEDED_COUNT', { count: exceededPauses }) }}
      </span>
    </div>

    <div class="flex-1 min-h-0 overflow-auto">
      <table class="w-full text-label-small">
        <thead
          class="sticky top-0 bg-n-surface-1 text-n-slate-11 text-start z-10"
        >
          <tr class="border-b border-n-weak">
            <th class="px-4 py-2 text-start font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.AGENT') }}
            </th>
            <th class="px-2 py-2 text-start font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.STATUS') }}
            </th>
            <th class="px-2 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.OPEN') }}
            </th>
            <th class="px-2 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.WAITING') }}
            </th>
            <th class="px-2 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.LONGEST_WAIT') }}
            </th>
            <th class="px-2 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.RESOLVED_TODAY') }}
            </th>
            <th class="px-2 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.FIRST_RESPONSE') }}
            </th>
            <th class="px-2 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.LAST_ACTIVITY') }}
            </th>
            <th class="px-4 py-2 text-end font-medium">
              {{ $t('SUPERVISION.AGENTS.COLUMNS.ACTIONS') }}
            </th>
          </tr>
        </thead>
        <tbody>
          <template v-for="row in rows" :key="row.id">
            <tr class="border-b border-n-weak hover:bg-n-alpha-1">
              <td class="px-4 py-2">
                <button
                  type="button"
                  class="flex items-center gap-2 text-start"
                  @click="toggleExpanded(row.id)"
                >
                  <span
                    class="size-3 flex-shrink-0 text-n-slate-11"
                    :class="
                      expandedId === row.id
                        ? 'i-lucide-chevron-down'
                        : 'i-lucide-chevron-right'
                    "
                  />
                  <Avatar
                    :name="row.name"
                    :src="row.thumbnail"
                    :size="24"
                    rounded-full
                  />
                  <span class="text-body-main text-n-slate-12">
                    {{ row.name }}
                  </span>
                </button>
              </td>
              <td class="px-2 py-2">
                <span
                  class="px-1.5 py-0.5 rounded"
                  :class="STATE_CLASSES[row.state]"
                >
                  {{ stateLabels[row.state] }}
                </span>
                <span
                  v-if="row.pause"
                  class="block mt-0.5"
                  :class="
                    isPauseExceeded(row.pause, now)
                      ? 'text-n-ruby-11'
                      : 'text-n-slate-11'
                  "
                >
                  {{
                    $t('SUPERVISION.AGENTS.PAUSE_INFO', {
                      reason: row.pause.reason_name,
                      minutes: pauseMinutes(row.pause, now),
                    })
                  }}
                  <template v-if="row.pause.max_duration_minutes">
                    {{
                      $t('SUPERVISION.AGENTS.PAUSE_LIMIT', {
                        limit: row.pause.max_duration_minutes,
                      })
                    }}
                  </template>
                </span>
              </td>
              <td class="px-2 py-2 text-end tabular-nums text-n-slate-12">
                {{ row.open }}
              </td>
              <td
                class="px-2 py-2 text-end tabular-nums"
                :class="row.waiting ? 'text-n-amber-11' : 'text-n-slate-11'"
              >
                {{ row.waiting }}
              </td>
              <td
                class="px-2 py-2 text-end tabular-nums"
                :class="
                  row.longestWait >= LONG_WAIT_MINUTES
                    ? 'text-n-ruby-11'
                    : 'text-n-slate-11'
                "
              >
                {{
                  row.longestWait
                    ? $t('SUPERVISION.AGENTS.MINUTES', {
                        minutes: row.longestWait,
                      })
                    : $t('SUPERVISION.AGENTS.NONE')
                }}
              </td>
              <td class="px-2 py-2 text-end tabular-nums text-n-slate-12">
                {{ row.resolvedToday }}
              </td>
              <td class="px-2 py-2 text-end tabular-nums text-n-slate-11">
                {{ formatSeconds(row.avgFirstResponseSeconds) }}
              </td>
              <td class="px-2 py-2 text-end text-n-slate-11">
                {{ lastActivity(row) }}
              </td>
              <td class="px-4 py-2">
                <div class="flex justify-end gap-1">
                  <Button
                    v-if="row.pause"
                    v-tooltip.top="$t('SUPERVISION.AGENTS.END_PAUSE')"
                    icon="i-lucide-play"
                    :is-loading="busyAction === `pause-${row.id}`"
                    amber
                    faded
                    xs
                    @click="endPause(row)"
                  />
                  <Button
                    v-tooltip.top="$t('SUPERVISION.AGENTS.TAKE_OVER_ALL')"
                    icon="i-lucide-user-check"
                    :disabled="!row.open || row.id === currentUserId"
                    :is-loading="busyAction === `take-agent-${row.id}`"
                    slate
                    faded
                    xs
                    @click="
                      takeOver(
                        conversationsOf(row.id).map(item => item.id),
                        `take-agent-${row.id}`
                      )
                    "
                  />
                  <Button
                    v-tooltip.top="$t('SUPERVISION.AGENTS.TRANSFER_ALL')"
                    icon="i-lucide-arrow-right-left"
                    :disabled="!row.open"
                    slate
                    faded
                    xs
                    @click="
                      openTransfer(
                        conversationsOf(row.id).map(item => item.id),
                        row.id
                      )
                    "
                  />
                </div>
              </td>
            </tr>
            <tr v-if="expandedId === row.id" class="bg-n-alpha-1">
              <td colspan="9" class="px-4 py-2">
                <p
                  v-if="!conversationsOf(row.id).length"
                  class="mb-0 py-2 text-n-slate-11"
                >
                  {{ $t('SUPERVISION.AGENTS.NO_CONVERSATIONS') }}
                </p>
                <div
                  v-for="conversation in conversationsOf(row.id)"
                  :key="conversation.id"
                  class="flex items-center justify-between gap-3 py-1.5 border-b border-n-weak last:border-b-0"
                >
                  <button
                    type="button"
                    class="flex flex-col min-w-0 text-start"
                    @click="emit('selectConversation', conversation.id)"
                  >
                    <span class="text-body-main text-n-slate-12 truncate">
                      {{ conversation.meta?.sender?.name }}
                      <span class="text-n-slate-10">
                        {{
                          $t('SUPERVISION.AGENTS.CONVERSATION_NUMBER', {
                            id: conversation.id,
                          })
                        }}
                      </span>
                    </span>
                    <span class="text-n-slate-11 truncate">
                      {{ conversation.last_non_activity_message?.content }}
                    </span>
                  </button>
                  <div class="flex flex-shrink-0 items-center gap-1">
                    <span
                      v-if="waitingMinutes(conversation, now)"
                      class="me-2 tabular-nums"
                      :class="
                        waitingMinutes(conversation, now) >= LONG_WAIT_MINUTES
                          ? 'text-n-ruby-11'
                          : 'text-n-slate-11'
                      "
                    >
                      {{
                        $t('SUPERVISION.WAITING', {
                          minutes: waitingMinutes(conversation, now),
                        })
                      }}
                    </span>
                    <Button
                      v-if="row.id !== currentUserId"
                      :label="$t('SUPERVISION.AGENTS.TAKE_OVER')"
                      :is-loading="busyAction === `take-${conversation.id}`"
                      slate
                      faded
                      xs
                      @click="
                        takeOver([conversation.id], `take-${conversation.id}`)
                      "
                    />
                    <Button
                      :label="$t('SUPERVISION.AGENTS.TRANSFER')"
                      slate
                      faded
                      xs
                      @click="openTransfer([conversation.id], row.id)"
                    />
                  </div>
                </div>
              </td>
            </tr>
          </template>
        </tbody>
      </table>
    </div>

    <TransferDialog
      ref="transferDialogRef"
      :agents="allRows"
      :teams="teams"
      @transferred="emit('changed')"
    />
  </div>
</template>
