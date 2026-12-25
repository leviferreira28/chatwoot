<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import PermissionGroupsAPI from 'dashboard/api/permissionGroups';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Grupos de permissão": what agents in each group may do beyond answering. Administrators
// may do everything; an agent in no group keeps the defaults.
const PERMISSIONS = [
  'view_audit',
  'return_to_queue',
  'mark_loyalty',
  'monitor_team',
  'view_reports',
];
// The reports a group with "Ver relatórios" may open
const REPORTS = [
  'overview',
  'conversations',
  'agents',
  'inboxes',
  'teams',
  'labels',
  'csat',
  'sla',
  'bot',
  'pauses',
  'returns',
  'calls',
  'meta',
  'audit',
];
const PERMISSION_LABELS = {
  view_audit: 'PERMISSION_GROUPS.PERMISSIONS.VIEW_AUDIT',
  return_to_queue: 'PERMISSION_GROUPS.PERMISSIONS.RETURN_TO_QUEUE',
  mark_loyalty: 'PERMISSION_GROUPS.PERMISSIONS.MARK_LOYALTY',
  monitor_team: 'PERMISSION_GROUPS.PERMISSIONS.MONITOR_TEAM',
  view_reports: 'PERMISSION_GROUPS.PERMISSIONS.VIEW_REPORTS',
};
const PERMISSION_HELP = {
  view_audit: 'PERMISSION_GROUPS.HELP.VIEW_AUDIT',
  return_to_queue: 'PERMISSION_GROUPS.HELP.RETURN_TO_QUEUE',
  mark_loyalty: 'PERMISSION_GROUPS.HELP.MARK_LOYALTY',
  monitor_team: 'PERMISSION_GROUPS.HELP.MONITOR_TEAM',
  view_reports: 'PERMISSION_GROUPS.HELP.VIEW_REPORTS',
};
const REPORT_LABELS = {
  overview: 'PERMISSION_GROUPS.REPORTS.OVERVIEW',
  conversations: 'PERMISSION_GROUPS.REPORTS.CONVERSATIONS',
  agents: 'PERMISSION_GROUPS.REPORTS.AGENTS',
  inboxes: 'PERMISSION_GROUPS.REPORTS.INBOXES',
  teams: 'PERMISSION_GROUPS.REPORTS.TEAMS',
  labels: 'PERMISSION_GROUPS.REPORTS.LABELS',
  csat: 'PERMISSION_GROUPS.REPORTS.CSAT',
  sla: 'PERMISSION_GROUPS.REPORTS.SLA',
  bot: 'PERMISSION_GROUPS.REPORTS.BOT',
  pauses: 'PERMISSION_GROUPS.REPORTS.PAUSES',
  returns: 'PERMISSION_GROUPS.REPORTS.RETURNS',
  calls: 'PERMISSION_GROUPS.REPORTS.CALLS',
};

const { t } = useI18n();
const store = useStore();
const agents = useMapGetter('agents/getAgents');

const groups = ref([]);
const isLoading = ref(true);
const isSaving = ref(false);
const dialogRef = ref(null);
const editing = ref(null);
const form = ref({ name: '', permissions: [], report_keys: [], user_ids: [] });

// Administrators may do everything, so only agents go into groups
const agentMembers = computed(() =>
  agents.value.filter(agent => agent.role !== 'administrator')
);

const groupOf = userId =>
  groups.value.find(group => group.user_ids.includes(userId));

const memberNames = group =>
  agents.value
    .filter(agent => group.user_ids.includes(agent.id))
    .map(agent => agent.available_name || agent.name)
    .join(', ');

const load = async () => {
  isLoading.value = true;
  try {
    const { data } = await PermissionGroupsAPI.get();
    groups.value = data.payload;
  } finally {
    isLoading.value = false;
  }
};

const openForm = group => {
  editing.value = group || null;
  form.value = group
    ? {
        name: group.name,
        permissions: [...group.permissions],
        report_keys: [...(group.report_keys || [])],
        user_ids: [...group.user_ids],
      }
    : { name: '', permissions: [], report_keys: [], user_ids: [] };
  dialogRef.value.open();
};

const toggle = (list, value, checked) => {
  const items = form.value[list].filter(item => item !== value);
  form.value[list] = checked ? [...items, value] : items;
};

const save = async () => {
  if (!form.value.name.trim()) {
    useAlert(t('PERMISSION_GROUPS.NAME_REQUIRED'));
    return;
  }
  isSaving.value = true;
  try {
    const payload = {
      ...form.value,
      name: form.value.name.trim(),
      report_keys: form.value.permissions.includes('view_reports')
        ? form.value.report_keys
        : [],
    };
    if (editing.value) {
      await PermissionGroupsAPI.update(editing.value.id, payload);
    } else {
      await PermissionGroupsAPI.create(payload);
    }
    dialogRef.value.close();
    useAlert(t('PERMISSION_GROUPS.SAVED'));
    await load();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('PERMISSION_GROUPS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const remove = async group => {
  try {
    await PermissionGroupsAPI.delete(group.id);
    useAlert(t('PERMISSION_GROUPS.REMOVED'));
    await load();
  } catch {
    useAlert(t('PERMISSION_GROUPS.ERROR'));
  }
};

onMounted(() => {
  store.dispatch('agents/get');
  load();
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('PERMISSION_GROUPS.TITLE')"
        :description="$t('PERMISSION_GROUPS.DESCRIPTION')"
      >
        <template #actions>
          <Button
            :label="$t('PERMISSION_GROUPS.NEW')"
            icon="i-lucide-plus"
            @click="openForm(null)"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-3">
        <p
          v-if="!groups.length"
          class="mb-0 text-body-main text-n-slate-11 text-center py-8"
        >
          {{ $t('PERMISSION_GROUPS.EMPTY') }}
        </p>
        <div
          v-for="group in groups"
          :key="group.id"
          class="flex flex-col gap-2 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
        >
          <div class="flex items-center gap-2">
            <span class="text-body-main font-medium text-n-slate-12">
              {{ group.name }}
            </span>
            <div class="flex gap-1 ms-auto">
              <Button
                v-tooltip.top="$t('PERMISSION_GROUPS.EDIT')"
                icon="i-lucide-pen"
                slate
                faded
                xs
                @click="openForm(group)"
              />
              <Button
                v-tooltip.top="$t('PERMISSION_GROUPS.REMOVE')"
                icon="i-lucide-trash-2"
                ruby
                faded
                xs
                @click="remove(group)"
              />
            </div>
          </div>
          <div class="flex flex-wrap gap-1">
            <span
              v-for="permission in group.permissions"
              :key="permission"
              class="px-2 py-0.5 rounded-md bg-n-alpha-2 text-label-small text-n-slate-12"
            >
              {{ $t(PERMISSION_LABELS[permission]) }}
            </span>
            <span
              v-for="report in group.permissions.includes('view_reports')
                ? group.report_keys
                : []"
              :key="report"
              class="px-2 py-0.5 rounded-md bg-n-teal-3 text-label-small text-n-teal-11"
            >
              {{ $t(REPORT_LABELS[report]) }}
            </span>
            <span
              v-if="!group.permissions.length"
              class="text-label-small text-n-slate-11"
            >
              {{ $t('PERMISSION_GROUPS.NO_PERMISSIONS') }}
            </span>
          </div>
          <span class="text-label-small text-n-slate-11">
            {{
              group.user_ids.length
                ? $t('PERMISSION_GROUPS.MEMBERS', {
                    names: memberNames(group),
                  })
                : $t('PERMISSION_GROUPS.NO_MEMBERS')
            }}
          </span>
        </div>
      </div>
    </template>
  </SettingsLayout>

  <Dialog
    ref="dialogRef"
    :title="
      editing ? $t('PERMISSION_GROUPS.EDIT') : $t('PERMISSION_GROUPS.NEW')
    "
    :confirm-button-label="$t('PERMISSION_GROUPS.SAVE')"
    :is-loading="isSaving"
    @confirm="save"
  >
    <div class="flex flex-col gap-4">
      <label class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('PERMISSION_GROUPS.NAME') }}
        </span>
        <input
          v-model="form.name"
          type="text"
          maxlength="60"
          class="!mb-0"
          :placeholder="$t('PERMISSION_GROUPS.NAME_PLACEHOLDER')"
        />
      </label>

      <div class="flex flex-col gap-2">
        <span class="text-label-small text-n-slate-11">
          {{ $t('PERMISSION_GROUPS.CAN') }}
        </span>
        <label
          v-for="permission in PERMISSIONS"
          :key="permission"
          class="flex items-center gap-2 text-body-main text-n-slate-12"
        >
          <Checkbox
            :model-value="form.permissions.includes(permission)"
            @update:model-value="
              checked => toggle('permissions', permission, checked)
            "
          />
          {{ $t(PERMISSION_LABELS[permission]) }}
          <HelpTip
            :title="$t(PERMISSION_LABELS[permission])"
            :text="$t(PERMISSION_HELP[permission])"
          />
        </label>
      </div>

      <div
        v-if="form.permissions.includes('view_reports')"
        class="flex flex-col gap-2"
      >
        <span class="text-label-small text-n-slate-11">
          {{ $t('PERMISSION_GROUPS.WHICH_REPORTS') }}
        </span>
        <div class="grid grid-cols-2 gap-1.5">
          <label
            v-for="report in REPORTS"
            :key="report"
            class="flex items-center gap-2 text-body-main text-n-slate-12"
          >
            <Checkbox
              :model-value="form.report_keys.includes(report)"
              @update:model-value="
                checked => toggle('report_keys', report, checked)
              "
            />
            {{ $t(REPORT_LABELS[report]) }}
          </label>
        </div>
      </div>

      <div class="flex flex-col gap-2">
        <span class="text-label-small text-n-slate-11">
          {{ $t('PERMISSION_GROUPS.WHO') }}
        </span>
        <div class="flex flex-col gap-1.5 max-h-56 overflow-y-auto">
          <label
            v-for="agent in agentMembers"
            :key="agent.id"
            class="flex items-center gap-2 text-body-main text-n-slate-12"
          >
            <Checkbox
              :model-value="form.user_ids.includes(agent.id)"
              @update:model-value="
                checked => toggle('user_ids', agent.id, checked)
              "
            />
            {{ agent.available_name || agent.name }}
            <span
              v-if="groupOf(agent.id) && groupOf(agent.id).id !== editing?.id"
              class="text-label-small text-n-slate-10"
            >
              {{
                $t('PERMISSION_GROUPS.IN_OTHER', {
                  group: groupOf(agent.id).name,
                })
              }}
            </span>
          </label>
        </div>
      </div>
    </div>
  </Dialog>
</template>
