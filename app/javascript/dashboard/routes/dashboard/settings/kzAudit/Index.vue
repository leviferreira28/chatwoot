<script setup>
import { onMounted, ref } from 'vue';
import AgentsAPI from 'dashboard/api/agents';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import AuditChanges from './AuditChanges.vue';
import AuditAccess from './AuditAccess.vue';

// "Auditoria" (as Opa! Suite's): Alterações (records created, changed or deleted, and
// sensitive actions in conversations) and Acessos (sign-in attempts). Kept for a year.
const TABS = ['CHANGES', 'ACCESS'];

const tab = ref('CHANGES');
const agents = ref([]);

onMounted(async () => {
  const response = await AgentsAPI.get();
  agents.value = response.data;
});
</script>

<template>
  <SettingsLayout :no-records-found="false" class="gap-6">
    <template #header>
      <BaseSettingsHeader
        :title="$t('KZ_AUDIT.TITLE')"
        :description="$t('KZ_AUDIT.DESCRIPTION')"
      />
    </template>

    <template #body>
      <div class="flex flex-col gap-4 mt-2">
        <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2 w-fit">
          <button
            v-for="key in TABS"
            :key="key"
            type="button"
            class="px-4 py-1.5 rounded-md text-label-small"
            :class="
              tab === key
                ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
                : 'text-n-slate-11 hover:text-n-slate-12'
            "
            @click="tab = key"
          >
            {{ $t(`KZ_AUDIT.TABS.${key}`) }}
          </button>
        </div>
        <AuditChanges v-if="tab === 'CHANGES'" :agents="agents" />
        <AuditAccess v-else :agents="agents" />
      </div>
    </template>
  </SettingsLayout>
</template>
