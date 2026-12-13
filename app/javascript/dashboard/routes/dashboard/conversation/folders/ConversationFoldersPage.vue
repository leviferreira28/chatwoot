<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { useConversationFolders } from 'dashboard/composables/useConversationFolders';
import { folderColorClass } from 'dashboard/helper/conversationFolders';
import SettingsLayout from 'dashboard/routes/dashboard/settings/SettingsLayout.vue';
import BaseSettingsHeader from 'dashboard/routes/dashboard/settings/components/BaseSettingsHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import ConversationFolderDialog from './ConversationFolderDialog.vue';

// "Minhas pastas": the agent creates folders to group conversations and act on all of them
// from the list's selection bar. The creator may share a folder with agents or teams and
// is the only one who edits or deletes it.
const { t } = useI18n();
const router = useRouter();
const currentUserId = useMapGetter('getCurrentUserID');
const agents = useMapGetter('agents/getAgents');
const teams = useMapGetter('teams/getTeams');
const { folders, fetchFolders, createFolder, updateFolder, deleteFolder } =
  useConversationFolders();

const isLoading = ref(true);
const isSaving = ref(false);
const dialogRef = ref(null);

const sharedSummary = folder => {
  const names = [
    ...folder.shared_team_ids.map(
      id => teams.value.find(team => team.id === id)?.name
    ),
    ...folder.shared_user_ids.map(id => {
      const agent = agents.value.find(item => item.id === id);
      return agent?.available_name || agent?.name;
    }),
  ].filter(Boolean);
  return names.length
    ? t('KZ_FOLDERS.SHARED_WITH', { names: names.join(', ') })
    : t('KZ_FOLDERS.ONLY_ME');
};

const rows = computed(() =>
  folders.value.map(folder => ({
    ...folder,
    sharedLabel: folder.is_owner
      ? sharedSummary(folder)
      : t('KZ_FOLDERS.SHARED_BY', { name: folder.owner.name }),
  }))
);

const save = async ({ id, ...attributes }) => {
  isSaving.value = true;
  try {
    if (id) {
      await updateFolder(id, attributes);
    } else {
      await createFolder(attributes);
    }
    dialogRef.value.close();
    useAlert(t('KZ_FOLDERS.SAVED'));
  } catch (error) {
    useAlert(error?.response?.data?.message || t('KZ_FOLDERS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const remove = async folder => {
  try {
    await deleteFolder(folder.id);
    useAlert(t('KZ_FOLDERS.DELETED'));
  } catch (error) {
    useAlert(t('KZ_FOLDERS.ERROR'));
  }
};

const openFolder = folder => {
  router.push({
    name: 'kz_folder_conversations',
    params: { folderId: folder.id },
  });
};

onMounted(async () => {
  try {
    await fetchFolders();
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <div class="w-full h-full overflow-y-auto">
    <SettingsLayout
      :is-loading="isLoading"
      :no-records-found="!rows.length"
      :no-records-message="$t('KZ_FOLDERS.EMPTY')"
    >
      <template #header>
        <BaseSettingsHeader
          :title="$t('KZ_FOLDERS.SIDEBAR')"
          :description="$t('KZ_FOLDERS.DESCRIPTION')"
        >
          <template #actions>
            <Button
              :label="$t('KZ_FOLDERS.NEW')"
              icon="i-lucide-folder-plus"
              size="sm"
              @click="dialogRef.open()"
            />
          </template>
        </BaseSettingsHeader>
      </template>
      <template #body>
        <ul class="flex flex-col gap-2 m-0 p-0 list-none">
          <li
            v-for="folder in rows"
            :key="folder.id"
            class="flex items-center gap-3 px-4 py-3 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak bg-n-solid-2"
          >
            <span
              class="size-3 flex-shrink-0 rounded-full"
              :class="folderColorClass(folder.color)"
            />
            <button
              type="button"
              class="flex flex-col flex-1 min-w-0 text-start"
              @click="openFolder(folder)"
            >
              <span class="text-body-main font-medium text-n-slate-12 truncate">
                {{ folder.name }}
              </span>
              <span class="text-label-small text-n-slate-11 truncate">
                {{
                  $t('KZ_FOLDERS.COUNT', {
                    count: folder.conversation_ids.length,
                  })
                }}
                · {{ folder.sharedLabel }}
              </span>
            </button>
            <template v-if="folder.is_owner">
              <Button
                v-tooltip.top="$t('KZ_FOLDERS.EDIT')"
                icon="i-woot-edit-pen"
                slate
                sm
                ghost
                @click="dialogRef.open(folder)"
              />
              <Button
                v-tooltip.top="$t('KZ_FOLDERS.DELETE')"
                icon="i-lucide-trash-2"
                ruby
                sm
                ghost
                @click="remove(folder)"
              />
            </template>
          </li>
        </ul>
      </template>
    </SettingsLayout>
    <ConversationFolderDialog
      ref="dialogRef"
      :is-saving="isSaving"
      :current-user-id="currentUserId"
      @save="save"
    />
  </div>
</template>
