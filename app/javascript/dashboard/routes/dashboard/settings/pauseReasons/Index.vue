<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import PauseReasonsAPI from 'dashboard/api/pauseReasons';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import PauseReasonDialog from './PauseReasonDialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import {
  BaseTable,
  BaseTableRow,
  BaseTableCell,
} from 'dashboard/components-next/table';

const { t } = useI18n();

const reasons = ref([]);
const isLoading = ref(false);
const isSaving = ref(false);
const dialogRef = ref(null);

const tableHeaders = computed(() => [
  t('AGENT_PAUSE.REASONS.NAME'),
  t('AGENT_PAUSE.REASONS.MAX_DURATION'),
  t('AGENT_PAUSE.REASONS.STATUS'),
  t('AGENT_PAUSE.REASONS.ACTIONS'),
]);

const fetchReasons = async () => {
  isLoading.value = true;
  try {
    const response = await PauseReasonsAPI.get();
    reasons.value = response.data.payload;
  } finally {
    isLoading.value = false;
  }
};

const saveReason = async ({ id, ...attributes }) => {
  isSaving.value = true;
  try {
    const payload = { pause_reason: attributes };
    if (id) {
      await PauseReasonsAPI.update(id, payload);
    } else {
      await PauseReasonsAPI.create(payload);
    }
    dialogRef.value.close();
    useAlert(t('AGENT_PAUSE.REASONS.SAVE_SUCCESS'));
    await fetchReasons();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('AGENT_PAUSE.REASONS.SAVE_ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const toggleActive = async reason => {
  try {
    await PauseReasonsAPI.update(reason.id, {
      pause_reason: { active: !reason.active },
    });
    await fetchReasons();
  } catch (error) {
    useAlert(t('AGENT_PAUSE.REASONS.SAVE_ERROR'));
  }
};

onMounted(fetchReasons);
</script>

<template>
  <SettingsLayout
    :is-loading="isLoading"
    :no-records-found="!reasons.length"
    :no-records-message="$t('AGENT_PAUSE.REASONS.EMPTY')"
  >
    <template #header>
      <BaseSettingsHeader
        :title="$t('AGENT_PAUSE.REASONS.HEADER')"
        :description="$t('AGENT_PAUSE.REASONS.DESCRIPTION')"
      >
        <template #actions>
          <Button
            :label="$t('AGENT_PAUSE.REASONS.ADD')"
            size="sm"
            @click="dialogRef.open()"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <BaseTable :headers="tableHeaders" :items="reasons">
        <template #row="{ items }">
          <BaseTableRow v-for="reason in items" :key="reason.id" :item="reason">
            <template #default>
              <BaseTableCell class="w-full">
                <span class="text-body-main text-n-slate-12">
                  {{ reason.name }}
                </span>
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                <span class="text-body-main text-n-slate-11">
                  {{
                    reason.max_duration_minutes ||
                    $t('AGENT_PAUSE.REASONS.NO_LIMIT')
                  }}
                </span>
              </BaseTableCell>
              <BaseTableCell class="whitespace-nowrap">
                <span
                  class="text-body-main"
                  :class="reason.active ? 'text-n-teal-11' : 'text-n-slate-10'"
                >
                  {{
                    reason.active
                      ? $t('AGENT_PAUSE.REASONS.ACTIVE')
                      : $t('AGENT_PAUSE.REASONS.INACTIVE')
                  }}
                </span>
              </BaseTableCell>
              <BaseTableCell align="end">
                <div class="flex gap-3 justify-end flex-shrink-0">
                  <Button
                    v-tooltip.top="$t('AGENT_PAUSE.REASONS.EDIT')"
                    icon="i-woot-edit-pen"
                    slate
                    sm
                    @click="dialogRef.open(reason)"
                  />
                  <Button
                    :label="
                      reason.active
                        ? $t('AGENT_PAUSE.REASONS.DEACTIVATE')
                        : $t('AGENT_PAUSE.REASONS.ACTIVATE')
                    "
                    slate
                    sm
                    faded
                    @click="toggleActive(reason)"
                  />
                </div>
              </BaseTableCell>
            </template>
          </BaseTableRow>
        </template>
      </BaseTable>
    </template>
    <PauseReasonDialog ref="dialogRef" :is-saving="isSaving" @save="saveReason" />
  </SettingsLayout>
</template>
