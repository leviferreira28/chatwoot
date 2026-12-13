import { computed, ref } from 'vue';
import ConversationFoldersAPI from 'dashboard/api/conversationFolders';

// "Minhas pastas", shared by the menu, the folder list, the bulk bar and the ⋮ menu: the
// folders the agent created or that were shared with them, each with its conversation ids
const folders = ref([]);
const isLoaded = ref(false);

const replaceFolder = folder => {
  const others = folders.value.filter(item => item.id !== folder.id);
  folders.value = [...others, folder].sort((a, b) =>
    a.name.localeCompare(b.name)
  );
};

const setConversationIds = (folderId, conversationIds) => {
  folders.value = folders.value.map(folder =>
    folder.id === folderId
      ? { ...folder, conversation_ids: conversationIds }
      : folder
  );
};

export function useConversationFolders() {
  const fetchFolders = async () => {
    const { data } = await ConversationFoldersAPI.get();
    folders.value = data;
    isLoaded.value = true;
  };

  const loadOnce = async () => {
    if (!isLoaded.value) await fetchFolders();
  };

  const findFolder = folderId =>
    folders.value.find(folder => folder.id === Number(folderId));

  const createFolder = async attributes => {
    const { data } = await ConversationFoldersAPI.create(attributes);
    replaceFolder(data);
    return data;
  };

  const updateFolder = async (folderId, attributes) => {
    const { data } = await ConversationFoldersAPI.update(folderId, attributes);
    replaceFolder(data);
    return data;
  };

  const deleteFolder = async folderId => {
    await ConversationFoldersAPI.delete(folderId);
    folders.value = folders.value.filter(folder => folder.id !== folderId);
  };

  const addConversations = async (folderId, conversationIds) => {
    const { data } = await ConversationFoldersAPI.addConversations(
      folderId,
      conversationIds
    );
    setConversationIds(folderId, data.conversation_ids);
    return data.added;
  };

  const removeConversations = async (folderId, conversationIds) => {
    const { data } = await ConversationFoldersAPI.removeConversations(
      folderId,
      conversationIds
    );
    setConversationIds(folderId, data.conversation_ids);
  };

  // Folders holding the conversation, for the ⋮ menu checkboxes
  const foldersOf = conversationId =>
    folders.value.filter(folder =>
      folder.conversation_ids.includes(conversationId)
    );

  return {
    folders: computed(() => folders.value),
    fetchFolders,
    loadOnce,
    findFolder,
    createFolder,
    updateFolder,
    deleteFolder,
    addConversations,
    removeConversations,
    foldersOf,
  };
}
