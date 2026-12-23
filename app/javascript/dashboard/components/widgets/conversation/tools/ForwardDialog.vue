<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { debounce } from '@chatwoot/utils';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import ContactAPI from 'dashboard/api/contacts';
import InternalChatAPI from 'dashboard/api/internalChat';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import { isForwardable, privateChatText } from './forwardMessages';

// Forwards messages of the conversation to other contacts (in any inbox the agent uses)
// or to a colleague in the private chat
const MAX_CONTACTS = 10;
const RECENT_MESSAGES = 30;

const { t } = useI18n();
const inboxes = useMapGetter('inboxes/getUsableInboxes');
const agents = useMapGetter('agents/getAgents');
const currentUser = useMapGetter('getCurrentUser');

const dialogRef = ref(null);
const conversation = ref(null);
const destination = ref('contacts');
const selectedMessageIds = ref([]);
const inboxId = ref(null);
const query = ref('');
const results = ref([]);
const selectedContacts = ref([]);
const agentId = ref(null);
const isSaving = ref(false);

const messages = computed(() =>
  (conversation.value?.messages || [])
    .filter(isForwardable)
    .slice(-RECENT_MESSAGES)
    .reverse()
);
const colleagues = computed(() =>
  agents.value.filter(agent => agent.id !== currentUser.value.id)
);
const isReady = computed(() => {
  if (!selectedMessageIds.value.length) return false;
  if (destination.value === 'contacts')
    return selectedContacts.value.length > 0;
  return !!agentId.value;
});

const open = (chat, messageId = null) => {
  conversation.value = chat;
  destination.value = 'contacts';
  selectedMessageIds.value = messageId ? [messageId] : [];
  inboxId.value = chat.inbox_id;
  query.value = '';
  results.value = [];
  selectedContacts.value = [];
  agentId.value = null;
  dialogRef.value.open();
};

const toggleMessage = (id, checked) => {
  selectedMessageIds.value = checked
    ? [...selectedMessageIds.value, id]
    : selectedMessageIds.value.filter(item => item !== id);
};

const search = debounce(async () => {
  if (query.value.trim().length < 2) {
    results.value = [];
    return;
  }
  const { data } = await ContactAPI.search(query.value.trim());
  results.value = data.payload.slice(0, 8);
}, 300);

const addContact = contact => {
  if (selectedContacts.value.length >= MAX_CONTACTS) return;
  if (!selectedContacts.value.some(item => item.id === contact.id)) {
    selectedContacts.value.push(contact);
  }
  query.value = '';
  results.value = [];
};
const removeContact = id => {
  selectedContacts.value = selectedContacts.value.filter(
    item => item.id !== id
  );
};

const forwardToContacts = () =>
  ConversationToolsAPI.forward(conversation.value.id, {
    messageIds: selectedMessageIds.value,
    contactIds: selectedContacts.value.map(contact => contact.id),
    inboxId: inboxId.value,
  });

const forwardToColleague = async () => {
  const chosen = messages.value
    .filter(message => selectedMessageIds.value.includes(message.id))
    .reverse();
  const { data: room } = await InternalChatAPI.createDirect(agentId.value);
  await InternalChatAPI.sendMessage(room.id, {
    content: privateChatText(chosen, conversation.value.meta?.sender?.name),
    sharedConversationId: conversation.value.id,
  });
};

const forward = async () => {
  isSaving.value = true;
  try {
    if (destination.value === 'contacts') {
      await forwardToContacts();
    } else {
      await forwardToColleague();
    }
    useAlert(t('CONVERSATION_TOOLS.FORWARD.DONE'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(
      error?.response?.data?.error || t('CONVERSATION_TOOLS.FORWARD.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.FORWARD.TITLE')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.FORWARD.CONFIRM')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="lg"
    @confirm="forward"
  >
    <div class="flex flex-col gap-4">
      <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
        <button
          v-for="option in ['contacts', 'private_chat']"
          :key="option"
          type="button"
          class="flex-1 py-1.5 rounded-md text-label-small"
          :class="
            destination === option
              ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="destination = option"
        >
          {{
            option === 'contacts'
              ? $t('CONVERSATION_TOOLS.FORWARD.TO_CONTACTS')
              : $t('CONVERSATION_TOOLS.FORWARD.TO_PRIVATE_CHAT')
          }}
        </button>
      </div>

      <div class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('CONVERSATION_TOOLS.FORWARD.MESSAGES') }}
        </span>
        <div
          class="flex flex-col gap-1 max-h-48 overflow-y-auto p-1 rounded-lg outline outline-1 outline-n-weak"
        >
          <label
            v-for="message in messages"
            :key="message.id"
            class="flex items-start gap-2 p-1.5 rounded-md hover:bg-n-alpha-1 cursor-pointer"
          >
            <Checkbox
              :model-value="selectedMessageIds.includes(message.id)"
              @update:model-value="
                checked => toggleMessage(message.id, checked)
              "
            />
            <span class="text-sm text-n-slate-12 line-clamp-2 break-words">
              {{
                message.content ||
                $t('CONVERSATION_TOOLS.FORWARD.ATTACHMENT', {
                  count: message.attachments?.length || 0,
                })
              }}
            </span>
          </label>
        </div>
      </div>

      <template v-if="destination === 'contacts'">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('CONVERSATION_TOOLS.FORWARD.INBOX') }}
          <select v-model="inboxId" class="!mb-0">
            <option v-for="inbox in inboxes" :key="inbox.id" :value="inbox.id">
              {{ inbox.name }}
            </option>
          </select>
        </label>
        <div class="relative flex flex-col gap-1">
          <input
            v-model="query"
            class="!mb-0"
            :placeholder="$t('CONVERSATION_TOOLS.FORWARD.SEARCH_CONTACT')"
            @input="search"
          />
          <div
            v-if="results.length"
            class="absolute z-10 w-full mt-10 p-1 rounded-lg shadow-lg bg-n-solid-2 outline outline-1 outline-n-weak"
          >
            <button
              v-for="contact in results"
              :key="contact.id"
              type="button"
              class="flex justify-between w-full gap-2 px-2 py-1.5 rounded-md text-sm text-start hover:bg-n-alpha-2"
              @click="addContact(contact)"
            >
              <span class="truncate text-n-slate-12">{{ contact.name }}</span>
              <span class="text-n-slate-10">{{ contact.phone_number }}</span>
            </button>
          </div>
          <div class="flex flex-wrap gap-1">
            <span
              v-for="contact in selectedContacts"
              :key="contact.id"
              class="inline-flex items-center gap-1 px-2 py-0.5 rounded-md bg-n-alpha-2 text-xs text-n-slate-12"
            >
              {{ contact.name }}
              <button
                type="button"
                class="i-lucide-x size-3"
                :aria-label="$t('CONVERSATION_TOOLS.FORWARD.REMOVE')"
                @click="removeContact(contact.id)"
              />
            </span>
          </div>
        </div>
      </template>

      <label
        v-else
        class="flex flex-col gap-1 text-label-small text-n-slate-11"
      >
        {{ $t('CONVERSATION_TOOLS.FORWARD.COLLEAGUE') }}
        <select v-model="agentId" class="!mb-0">
          <option :value="null" disabled>
            {{ $t('CONVERSATION_TOOLS.FORWARD.PICK_COLLEAGUE') }}
          </option>
          <option v-for="agent in colleagues" :key="agent.id" :value="agent.id">
            {{ agent.name }}
          </option>
        </select>
      </label>
    </div>
  </Dialog>
</template>
