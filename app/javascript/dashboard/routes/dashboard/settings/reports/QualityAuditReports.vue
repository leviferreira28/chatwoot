<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import { useAdmin } from 'dashboard/composables/useAdmin';
import QualityAuditAPI from 'dashboard/api/qualityAudit';
import { monthLabel, pastMonths } from 'dashboard/helper/qualityAudit';
import ReportHeader from './components/ReportHeader.vue';
import QualityAuditSummary from './components/qualityAudit/QualityAuditSummary.vue';
import QualityAuditItems from './components/qualityAudit/QualityAuditItems.vue';
import QualityAuditItemDialog from './components/qualityAudit/QualityAuditItemDialog.vue';
import QualityAuditSettingsDialog from './components/qualityAudit/QualityAuditSettingsDialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Select from 'dashboard/components-next/select/Select.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// "Relatórios › Auditoria": the monthly quality audit of the attendances. Pick a month to see
// its results; administrators configure it and audit a month by hand ("Auditar agora")
const POLL_MS = 15000;

const { t } = useI18n();
const store = useStore();
const { isAdmin } = useAdmin();

const runs = ref([]);
const runId = ref('');
const run = ref(null);
const isLoading = ref(false);
const isStarting = ref(false);
const startMonth = ref(pastMonths()[0]);
const agentFilter = ref('');
const teamFilter = ref('');
const classFilter = ref('');
const itemDialog = ref(null);
const settingsDialog = ref(null);
const startDialog = ref(null);
let pollTimer = null;

const runOptions = computed(() =>
  runs.value.map(item => ({
    value: item.id,
    label: t('QUALITY_AUDIT.MONTH_OPTION', {
      month: monthLabel(item.period_start),
    }),
  }))
);
const monthOptions = computed(() =>
  pastMonths().map(month => ({
    value: month,
    label: monthLabel(`${month}-01`),
  }))
);
const progress = computed(() => {
  if (!run.value?.items_count) return 0;
  return Math.round(
    ((run.value.done + run.value.failed) / run.value.items_count) * 100
  );
});
const startsOver = computed(() =>
  runs.value.some(item => item.period_start.startsWith(startMonth.value))
);

const stopPolling = () => {
  clearTimeout(pollTimer);
  pollTimer = null;
};

const loadRun = async () => {
  stopPolling();
  if (!runId.value) {
    run.value = null;
    return;
  }
  isLoading.value = !run.value || run.value.id !== runId.value;
  try {
    const { data } = await QualityAuditAPI.getRun(runId.value);
    run.value = data;
    // A running month refreshes itself until all its conversations are audited
    if (data.status === 'running') pollTimer = setTimeout(loadRun, POLL_MS);
  } catch (error) {
    useAlert(t('QUALITY_AUDIT.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const loadRuns = async (selectId = null) => {
  try {
    const { data } = await QualityAuditAPI.getRuns();
    runs.value = data.payload;
    runId.value = selectId || runs.value[0]?.id || '';
    await loadRun();
  } catch (error) {
    useAlert(t('QUALITY_AUDIT.LOAD_ERROR'));
  }
};

const selectRun = value => {
  runId.value = value;
  agentFilter.value = '';
  teamFilter.value = '';
  classFilter.value = '';
  loadRun();
};

const startRun = async () => {
  isStarting.value = true;
  try {
    const { data } = await QualityAuditAPI.startRun(startMonth.value);
    startDialog.value?.close();
    useAlert(t('QUALITY_AUDIT.STARTED', { count: data.items_count }));
    await loadRuns(data.id);
  } catch (error) {
    useAlert(error.response?.data?.error || t('QUALITY_AUDIT.START_ERROR'));
  } finally {
    isStarting.value = false;
  }
};

const downloadReport = async () => {
  try {
    const { data } = await QualityAuditAPI.getReport(run.value.id);
    window.location.href = data.url;
  } catch (error) {
    useAlert(t('QUALITY_AUDIT.LOAD_ERROR'));
  }
};

const selectAgent = userId => {
  agentFilter.value = userId;
  classFilter.value = '';
};

onMounted(() => {
  store.dispatch('agents/get');
  loadRuns();
});
onBeforeUnmount(stopPolling);
</script>

<template>
  <div class="flex flex-col gap-8 pb-10">
    <ReportHeader
      :header-title="$t('QUALITY_AUDIT.HEADER')"
      :header-description="$t('QUALITY_AUDIT.DESCRIPTION')"
    />

    <section class="flex flex-wrap items-center gap-3">
      <Select
        v-if="runs.length"
        :model-value="runId"
        :options="runOptions"
        @update:model-value="selectRun"
      />
      <Button
        v-if="run?.has_report"
        :label="$t('QUALITY_AUDIT.DOWNLOAD')"
        icon="i-lucide-download"
        link
        sm
        @click="downloadReport"
      />
      <div v-if="isAdmin" class="flex gap-2 ms-auto">
        <Button
          :label="$t('QUALITY_AUDIT.SETTINGS.BUTTON')"
          icon="i-lucide-settings"
          slate
          faded
          sm
          @click="settingsDialog.open()"
        />
        <Button
          :label="$t('QUALITY_AUDIT.START')"
          icon="i-lucide-play"
          sm
          @click="startDialog.open()"
        />
      </div>
    </section>

    <p
      v-if="!runs.length && !isLoading"
      class="px-4 py-3 rounded-lg bg-n-solid-2 text-body-main text-n-slate-11"
    >
      {{
        isAdmin ? $t('QUALITY_AUDIT.EMPTY_ADMIN') : $t('QUALITY_AUDIT.EMPTY')
      }}
    </p>

    <template v-if="run && !isLoading">
      <div
        v-if="run.status === 'running'"
        class="flex flex-col gap-2 px-4 py-3 rounded-lg bg-n-blue-2 text-body-main text-n-blue-11"
      >
        <span>
          {{
            $t('QUALITY_AUDIT.RUNNING', {
              done: run.done + run.failed,
              total: run.items_count,
            })
          }}
        </span>
        <div class="h-2 overflow-hidden rounded-full bg-n-blue-4">
          <div class="h-full bg-n-blue-9" :style="{ width: `${progress}%` }" />
        </div>
      </div>
      <p
        v-if="run.failed"
        class="px-4 py-2 rounded-lg bg-n-amber-2 text-body-main text-n-amber-11"
      >
        {{ $t('QUALITY_AUDIT.FAILED_ITEMS', { count: run.failed }) }}
      </p>
      <p
        v-if="run.error"
        class="px-4 py-2 rounded-lg bg-n-ruby-2 text-body-main text-n-ruby-11"
      >
        {{ $t('QUALITY_AUDIT.REPORT_ERROR', { error: run.error }) }}
      </p>
      <p
        v-if="!run.items_count"
        class="px-4 py-3 rounded-lg bg-n-solid-2 text-body-main text-n-slate-11"
      >
        {{ $t('QUALITY_AUDIT.NO_ITEMS') }}
      </p>
      <template v-else>
        <QualityAuditSummary
          :run="run"
          @select-agent="selectAgent"
          @open-item="itemDialog.open($event)"
        />
        <QualityAuditItems
          v-model:agent-id="agentFilter"
          v-model:team-id="teamFilter"
          v-model:classification="classFilter"
          :items="run.items"
          @open-item="itemDialog.open($event)"
        />
      </template>
    </template>

    <QualityAuditItemDialog ref="itemDialog" />
    <QualityAuditSettingsDialog ref="settingsDialog" />
    <Dialog
      ref="startDialog"
      :title="$t('QUALITY_AUDIT.START_DIALOG.TITLE')"
      :description="$t('QUALITY_AUDIT.START_DIALOG.DESCRIPTION')"
      :confirm-button-label="$t('QUALITY_AUDIT.START_DIALOG.CONFIRM')"
      :is-loading="isStarting"
      @confirm="startRun"
    >
      <div class="flex flex-col gap-3">
        <Select v-model="startMonth" :options="monthOptions" />
        <p v-if="startsOver" class="text-body-main text-n-amber-11">
          {{ $t('QUALITY_AUDIT.START_DIALOG.STARTS_OVER') }}
        </p>
      </div>
    </Dialog>
  </div>
</template>
