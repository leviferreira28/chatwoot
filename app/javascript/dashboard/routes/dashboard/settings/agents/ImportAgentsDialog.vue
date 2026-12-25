<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import TeamsAPI from 'dashboard/api/teams';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import {
  MAX_ROWS,
  parseAgentSheet,
  templateCsv,
  validateAgentRows,
} from 'dashboard/helper/agentImport';

// Import agents from a spreadsheet: download the template, fill it, pick the CSV, check
// the rows and create the valid ones. Every agent gets the invitation e-mail.
const { t } = useI18n();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const teams = useMapGetter('teams/getTeams');

const dialogRef = ref(null);
const fileInputRef = ref(null);
const rows = ref([]);
const fileName = ref('');
const isImporting = ref(false);
const results = ref(null);

const validRows = computed(() => rows.value.filter(row => !row.errors.length));
const tooMany = computed(() => rows.value.length > MAX_ROWS);

const open = () => {
  rows.value = [];
  fileName.value = '';
  results.value = null;
  store.dispatch('teams/get');
  dialogRef.value.open();
};

const downloadTemplate = () => {
  const link = document.createElement('a');
  link.href = URL.createObjectURL(
    new Blob([templateCsv()], { type: 'text/csv;charset=utf-8' })
  );
  link.download = 'modelo-agentes.csv';
  link.click();
  URL.revokeObjectURL(link.href);
};

const readFile = async event => {
  const [file] = event.target.files;
  if (!file) return;
  fileName.value = file.name;
  results.value = null;
  rows.value = validateAgentRows(parseAgentSheet(await file.text()), {
    existingEmails: agents.value.map(agent => agent.email),
    teams: teams.value,
  });
  event.target.value = '';
};

const errorText = row =>
  row.errors
    .map(error =>
      t(`AGENT_IMPORT.ERRORS.${error}`, { teams: row.unknownTeams.join(', ') })
    )
    .join(' · ');

const importAgent = async row => {
  const agent = await store.dispatch('agents/create', {
    name: row.name,
    email: row.email,
    role: row.role,
    ...(row.sipUsername && {
      sip_username: row.sipUsername,
      sip_password: row.sipPassword,
    }),
  });
  await Promise.all(
    row.teamIds.map(teamId =>
      TeamsAPI.addAgents({ teamId, agentsList: [agent.id] })
    )
  );
};

// One at a time, so one bad row never stops the others
const importRows = async () => {
  isImporting.value = true;
  const failed = [];
  let created = 0;
  await validRows.value.reduce(async (previous, row) => {
    await previous;
    try {
      await importAgent(row);
      created += 1;
    } catch (error) {
      failed.push(`${row.email}: ${error?.response?.data?.message || '—'}`);
    }
  }, Promise.resolve());
  isImporting.value = false;
  results.value = { created, failed };
  rows.value = [];
  useAlert(t('AGENT_IMPORT.DONE', { count: created }));
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('AGENT_IMPORT.TITLE')"
    :description="$t('AGENT_IMPORT.DESCRIPTION')"
    :confirm-button-label="
      $t('AGENT_IMPORT.CONFIRM', { count: validRows.length })
    "
    :disable-confirm-button="!validRows.length || tooMany"
    :is-loading="isImporting"
    width="2xl"
    @confirm="importRows"
  >
    <div class="flex flex-col gap-4">
      <div class="flex flex-wrap items-center gap-2">
        <Button
          :label="$t('AGENT_IMPORT.TEMPLATE')"
          icon="i-lucide-download"
          variant="faded"
          color="slate"
          size="sm"
          @click="downloadTemplate"
        />
        <Button
          :label="$t('AGENT_IMPORT.PICK_FILE')"
          icon="i-lucide-file-spreadsheet"
          size="sm"
          @click="fileInputRef.click()"
        />
        <span v-if="fileName" class="text-label-small text-n-slate-11">
          {{ fileName }}
        </span>
        <input
          ref="fileInputRef"
          type="file"
          accept=".csv,text/csv"
          class="hidden"
          @change="readFile"
        />
      </div>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('AGENT_IMPORT.COLUMNS') }}
      </p>
      <p v-if="tooMany" class="mb-0 text-label-small text-n-ruby-11">
        {{ $t('AGENT_IMPORT.TOO_MANY', { max: MAX_ROWS }) }}
      </p>
      <div
        v-if="rows.length"
        class="max-h-80 overflow-y-auto rounded-lg outline outline-1 outline-n-weak"
      >
        <table class="w-full text-label-small">
          <thead class="sticky top-0 bg-n-solid-2">
            <tr class="text-start text-n-slate-11">
              <th class="px-3 py-2 text-start">
                {{ $t('AGENT_IMPORT.LINE') }}
              </th>
              <th class="px-3 py-2 text-start">
                {{ $t('AGENT_IMPORT.NAME') }}
              </th>
              <th class="px-3 py-2 text-start">
                {{ $t('AGENT_IMPORT.EMAIL') }}
              </th>
              <th class="px-3 py-2 text-start">
                {{ $t('AGENT_IMPORT.ROLE') }}
              </th>
              <th class="px-3 py-2 text-start">
                {{ $t('AGENT_IMPORT.TEAMS') }}
              </th>
              <th class="px-3 py-2 text-start">
                {{ $t('AGENT_IMPORT.SIP') }}
              </th>
            </tr>
          </thead>
          <tbody>
            <template v-for="row in rows" :key="row.line">
              <tr class="border-t border-n-weak text-n-slate-12">
                <td class="px-3 py-2 tabular-nums">{{ row.line }}</td>
                <td class="px-3 py-2">{{ row.name }}</td>
                <td class="px-3 py-2">{{ row.email }}</td>
                <td class="px-3 py-2">
                  {{
                    row.role
                      ? $t(`AGENT_MGMT.AGENT_TYPES.${row.role.toUpperCase()}`)
                      : ''
                  }}
                </td>
                <td class="px-3 py-2">{{ row.teamNames.join(', ') }}</td>
                <td class="px-3 py-2">{{ row.sipUsername }}</td>
              </tr>
              <tr v-if="row.errors.length">
                <td colspan="6" class="px-3 pb-2 text-n-ruby-11">
                  {{ errorText(row) }}
                </td>
              </tr>
            </template>
          </tbody>
        </table>
      </div>
      <div
        v-if="results"
        class="flex flex-col gap-1 p-3 rounded-lg bg-n-alpha-1 text-label-small"
      >
        <span class="text-n-teal-11">
          {{ $t('AGENT_IMPORT.DONE', { count: results.created }) }}
        </span>
        <span
          v-for="failure in results.failed"
          :key="failure"
          class="text-n-ruby-11"
        >
          {{ failure }}
        </span>
      </div>
    </div>
  </Dialog>
</template>
