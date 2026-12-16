<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useConversationFolders } from 'dashboard/composables/useConversationFolders';
import {
  FOLDER_COLORS,
  folderColorClass,
} from 'dashboard/helper/conversationFolders';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// From the conversation's ⋮ menu or the HubSoft alert strip: put the conversation in
// "Minhas pastas" or take it out, or create a folder right there with the conversation in it
const { t } = useI18n();
const router = useRouter();
const {
  folders,
  loadOnce,
  createFolder,
  addConversations,
  removeConversations,
} = useConversationFolders();

const dialogRef = ref(null);
const conversationId = ref(null);
const busyFolderId = ref(null);

const items = computed(() =>
  folders.value.map(folder => ({
    ...folder,
    contains: folder.conversation_ids.includes(conversationId.value),
  }))
);

const open = async id => {
  conversationId.value = id;
  dialogRef.value.open();
  await loadOnce();
};

// Choosing a folder puts the conversation in it and closes, back to the conversation
const addedTo = folder => {
  useAlert(t('KZ_FOLDERS.ADDED_TO', { name: folder.name }));
  dialogRef.value.close();
};

const toggle = async folder => {
  busyFolderId.value = folder.id;
  try {
    if (folder.contains) {
      await removeConversations(folder.id, [conversationId.value]);
    } else {
      await addConversations(folder.id, [conversationId.value]);
      addedTo(folder);
    }
  } catch (error) {
    useAlert(t('KZ_FOLDERS.ERROR'));
  } finally {
    busyFolderId.value = null;
  }
};

const newFolderName = ref('');
const isCreating = ref(false);

// The new folder takes the next color in the list and gets the conversation at once
const createWithConversation = async () => {
  const name = newFolderName.value.trim();
  if (!name) return;
  isCreating.value = true;
  try {
    const color = FOLDER_COLORS[folders.value.length % FOLDER_COLORS.length];
    const folder = await createFolder({ name, color });
    await addConversations(folder.id, [conversationId.value]);
    newFolderName.value = '';
    addedTo(folder);
  } catch (error) {
    useAlert(error?.response?.data?.message || t('KZ_FOLDERS.ERROR'));
  } finally {
    isCreating.value = false;
  }
};

const manage = () => {
  dialogRef.value.close();
  router.push({ name: 'kz_folders_manage' });
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('KZ_FOLDERS.PICK_TITLE')"
    :show-confirm-button="false"
    :cancel-button-label="$t('KZ_FOLDERS.CLOSE')"
  >
    <ul v-if="items.length" class="flex flex-col gap-1 m-0 p-0 list-none">
      <li v-for="folder in items" :key="folder.id">
        <label
          class="flex items-center gap-3 px-3 py-2 rounded-lg cursor-pointer hover:bg-n-alpha-1"
        >
          <input
            type="checkbox"
            class="!m-0"
            :checked="folder.contains"
            :disabled="busyFolderId === folder.id"
            @change="toggle(folder)"
          />
          <span
            class="size-2.5 flex-shrink-0 rounded-full"
            :class="folderColorClass(folder.color)"
          />
          <span class="text-body-main text-n-slate-12 truncate">
            {{ folder.name }}
          </span>
        </label>
      </li>
    </ul>
    <p v-else class="mb-0 text-body-main text-n-slate-11">
      {{ $t('KZ_FOLDERS.NO_FOLDERS') }}
    </p>
    <!-- Not a form: the dialog already is one, and Enter would close it -->
    <div class="flex items-center gap-2 mt-3">
      <input
        v-model="newFolderName"
        type="text"
        maxlength="60"
        class="!mb-0 flex-1"
        :placeholder="$t('KZ_FOLDERS.CREATE_HERE')"
        @keydown.enter.prevent="createWithConversation"
      />
      <button
        type="button"
        class="flex items-center gap-1 h-9 px-3 rounded-lg bg-n-brand text-white text-label-small disabled:opacity-50"
        :disabled="!newFolderName.trim() || isCreating"
        @click="createWithConversation"
      >
        <span class="i-lucide-folder-plus size-4" />
        {{ $t('KZ_FOLDERS.CREATE_AND_ADD') }}
      </button>
    </div>
    <button
      type="button"
      class="self-start mt-2 text-label-small text-n-blue-11 hover:underline"
      @click="manage"
    >
      {{ $t('KZ_FOLDERS.MANAGE') }}
    </button>
  </Dialog>
</template>
