<script setup>
import { onMounted, ref } from 'vue';
import PermissionGroupsAPI from 'dashboard/api/permissionGroups';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Grupo de permissão" on the add/edit agent dialogs; blank keeps the agent on the defaults
const groupId = defineModel({ type: [Number, String], default: '' });

const groups = ref([]);

onMounted(async () => {
  try {
    const { data } = await PermissionGroupsAPI.get();
    groups.value = data.payload;
  } catch (error) {
    groups.value = [];
  }
});
</script>

<template>
  <div class="w-full">
    <label>
      <span class="inline-flex items-center gap-1">
        {{ $t('AGENT_MGMT.PERMISSION_GROUP.LABEL') }}
        <HelpTip :text="$t('AGENT_MGMT.PERMISSION_GROUP.HELP')" />
      </span>
      <select v-model="groupId">
        <option value="">{{ $t('AGENT_MGMT.PERMISSION_GROUP.NONE') }}</option>
        <option v-for="group in groups" :key="group.id" :value="group.id">
          {{ group.name }}
        </option>
      </select>
    </label>
  </div>
</template>
