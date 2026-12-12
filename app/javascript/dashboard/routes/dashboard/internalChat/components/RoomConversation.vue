<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { useAlert } from 'dashboard/composables';
import {
  arrangeMessages,
  dayLabel,
  readState,
} from 'dashboard/helper/internalChatMessages';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import MessageItem from './MessageItem.vue';
import Composer from './Composer.vue';

// The open room: header with search, messages by day, typing line and composer. Used by
// the chat page and by the floating chat window.
defineProps({
  compact: {
    type: Boolean,
    default: false,
  },
});

const TYPING_REFRESH_MS = 1000;
const HIGHLIGHT_MS = 2000;
const SEARCH_DELAY_MS = 300;

const { t } = useI18n();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');
const {
  messagesByRoom,
  activeRoomId,
  activeRoom,
  loadOlder,
  sendMessage,
  editMessage,
  deleteMessage,
  react,
  searchMessages,
  typingNames,
  setTyping,
} = useInternalChat();
const { isRegistered: isPhoneReady, call } = useSoftphone();

const messageListRef = ref(null);
const hasOlder = ref(true);
const clock = ref(Date.now());
const replyingTo = ref(null);
const editing = ref(null);
const deleteDialogRef = ref(null);
const pendingDelete = ref(null);
const highlightedId = ref(null);
const isSearchOpen = ref(false);
const searchQuery = ref('');
const searchResults = ref([]);
let searchTimer = null;

useIntervalFn(() => {
  clock.value = Date.now();
}, TYPING_REFRESH_MS);

const messages = computed(() => messagesByRoom.value[activeRoomId.value] || []);

const agentById = id => agents.value.find(agent => agent.id === id);

const arranged = computed(() => arrangeMessages(messages.value));
const agentName = agent => agent.available_name || agent.name;
const mentionNames = computed(() => agents.value.map(agentName));

// Who can be @mentioned: the other members, or everyone in the general room
const mentionable = computed(() => {
  const room = activeRoom.value;
  if (!room) return [];
  const people =
    room.room_type === 'general'
      ? agents.value.map(agent => ({ id: agent.id, name: agentName(agent) }))
      : room.members;
  return people.filter(person => person.id !== currentUserId.value);
});

const separatorLabel = timestamp => {
  const label = dayLabel(timestamp);
  return label.key ? t(`INTERNAL_CHAT.DAYS.${label.key}`) : label.date;
};

const otherMember = computed(() => {
  if (activeRoom.value?.room_type !== 'direct') return null;
  return activeRoom.value.members.find(
    member => member.id !== currentUserId.value
  );
});

const statusLabel = status => {
  if (status === 'online') return t('INTERNAL_CHAT.ONLINE');
  if (status === 'busy') return t('INTERNAL_CHAT.BUSY');
  return t('INTERNAL_CHAT.OFFLINE');
};

const subtitle = computed(() => {
  const room = activeRoom.value;
  if (!room) return '';
  if (room.room_type === 'direct' && otherMember.value) {
    return statusLabel(agentById(otherMember.value.id)?.availability_status);
  }
  if (room.room_type === 'group') {
    return t('INTERNAL_CHAT.MEMBERS', { count: room.members.length });
  }
  return '';
});

const roomTitle = computed(() =>
  activeRoom.value?.room_type === 'general'
    ? t('INTERNAL_CHAT.GENERAL')
    : activeRoom.value?.name
);

const typingLabel = computed(() => {
  // Re-evaluated every second so a typer who went quiet disappears
  if (!clock.value) return '';
  const names = typingNames(activeRoomId.value);
  if (!names.length) return '';
  if (names.length === 1) {
    return t('INTERNAL_CHAT.TYPING_ONE', { name: names[0] });
  }
  return t('INTERNAL_CHAT.TYPING_MANY', { names: names.join(', ') });
});

const scrollToBottom = async () => {
  await nextTick();
  const list = messageListRef.value;
  if (list) list.scrollTop = list.scrollHeight;
};

const showOlder = async () => {
  const loaded = await loadOlder(activeRoomId.value);
  hasOlder.value = loaded > 0;
};

const handleSend = async ({ payload, resolve, reject }) => {
  try {
    await sendMessage(activeRoomId.value, payload);
    replyingTo.value = null;
    resolve();
    scrollToBottom();
  } catch (error) {
    reject(error);
  }
};

const runAction = async action => {
  try {
    await action();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('INTERNAL_CHAT.ACTION_ERROR'));
  }
};

const saveEdit = content =>
  runAction(async () => {
    await editMessage(activeRoomId.value, editing.value.id, content);
    editing.value = null;
  });

const askDelete = message => {
  pendingDelete.value = message;
  deleteDialogRef.value.open();
};

const confirmDelete = () =>
  runAction(async () => {
    await deleteMessage(activeRoomId.value, pendingDelete.value.id);
    deleteDialogRef.value.close();
  });

const reactTo = (message, emoji) =>
  runAction(() => react(activeRoomId.value, message.id, emoji));

// Scrolls to a message on screen and flashes it
const jumpTo = messageId => {
  const element = document.getElementById(`internal-message-${messageId}`);
  if (!element) {
    useAlert(t('INTERNAL_CHAT.NOT_LOADED'));
    return;
  }
  element.scrollIntoView({ behavior: 'smooth', block: 'center' });
  highlightedId.value = messageId;
  setTimeout(() => {
    highlightedId.value = null;
  }, HIGHLIGHT_MS);
};

watch(searchQuery, query => {
  clearTimeout(searchTimer);
  if (query.trim().length < 2) {
    searchResults.value = [];
    return;
  }
  searchTimer = setTimeout(async () => {
    searchResults.value = await searchMessages(activeRoomId.value, query);
  }, SEARCH_DELAY_MS);
});

const toggleSearch = () => {
  isSearchOpen.value = !isSearchOpen.value;
  searchQuery.value = '';
};

const callColleague = () => {
  if (otherMember.value?.extension) call(otherMember.value.extension);
};

watch(activeRoomId, () => {
  hasOlder.value = true;
  replyingTo.value = null;
  editing.value = null;
  isSearchOpen.value = false;
});

// A new last message (sent, received or another room opened) goes to the bottom; edits
// and reactions keep the scroll where it is
watch(() => [activeRoomId.value, messages.value.at(-1)?.id], scrollToBottom, {
  immediate: true,
});
</script>

<template>
  <section class="flex flex-col flex-1 min-w-0 min-h-0">
    <header
      class="flex items-center justify-between gap-2 border-b border-n-weak"
      :class="compact ? 'px-2 py-2' : 'px-4 py-3'"
    >
      <slot name="start" />
      <div class="flex flex-col flex-1 min-w-0">
        <h1
          class="text-n-slate-12 truncate"
          :class="compact ? 'text-label' : 'text-heading-2'"
        >
          {{ roomTitle }}
        </h1>
        <span class="text-label-small text-n-slate-11">{{ subtitle }}</span>
      </div>
      <Button
        v-tooltip.left="$t('INTERNAL_CHAT.SEARCH_MESSAGES')"
        icon="i-lucide-search"
        slate
        faded
        sm
        :aria-label="$t('INTERNAL_CHAT.SEARCH_MESSAGES')"
        @click="toggleSearch"
      />
      <Button
        v-if="otherMember"
        v-tooltip.left="
          otherMember.extension
            ? $t('INTERNAL_CHAT.CALL', { extension: otherMember.extension })
            : $t('INTERNAL_CHAT.NO_EXTENSION')
        "
        icon="i-lucide-phone"
        :disabled="!otherMember.extension || !isPhoneReady"
        slate
        faded
        sm
        @click="callColleague"
      />
    </header>
    <div
      v-if="isSearchOpen"
      class="flex flex-col gap-1 p-2 border-b border-n-weak"
    >
      <input
        v-model="searchQuery"
        type="search"
        class="!mb-0 !py-1"
        :placeholder="$t('INTERNAL_CHAT.SEARCH_MESSAGES')"
      />
      <ul v-if="searchResults.length" class="max-h-48 overflow-y-auto">
        <li v-for="result in searchResults" :key="result.id">
          <button
            type="button"
            class="flex flex-col w-full px-2 py-1 rounded-md text-start hover:bg-n-alpha-2"
            @click="jumpTo(result.id)"
          >
            <span class="text-label-small text-n-slate-11">
              {{ result.sender?.name }} ·
              {{ separatorLabel(result.created_at) }}
            </span>
            <span class="text-body-main text-n-slate-12 truncate">
              {{ result.content }}
            </span>
          </button>
        </li>
      </ul>
      <p
        v-else-if="searchQuery.trim().length >= 2"
        class="mb-0 px-2 text-label-small text-n-slate-11"
      >
        {{ $t('INTERNAL_CHAT.NO_RESULTS') }}
      </p>
    </div>

    <div
      ref="messageListRef"
      class="flex flex-col flex-1 overflow-y-auto"
      :class="compact ? 'p-3' : 'p-4'"
    >
      <Button
        v-if="hasOlder && messages.length"
        :label="$t('INTERNAL_CHAT.LOAD_OLDER')"
        link
        sm
        class="self-center"
        @click="showOlder"
      />
      <p v-if="!messages.length" class="m-auto text-body-main text-n-slate-11">
        {{ $t('INTERNAL_CHAT.NO_MESSAGES') }}
      </p>
      <template v-for="item in arranged" :key="item.message.id">
        <div
          v-if="item.newDay"
          class="sticky top-0 z-[5] self-center my-2 px-3 py-0.5 rounded-full bg-n-solid-2 shadow-sm text-label-small text-n-slate-11"
        >
          {{ separatorLabel(item.message.created_at) }}
        </div>
        <MessageItem
          :message="item.message"
          :is-mine="item.message.sender?.id === currentUserId"
          :starts-group="item.startsGroup"
          :read-state="readState(item.message, activeRoom?.read_receipts)"
          :mention-names="mentionNames"
          :highlighted="highlightedId === item.message.id"
          @reply="replyingTo = item.message"
          @edit="editing = item.message"
          @delete="askDelete(item.message)"
          @react="emoji => reactTo(item.message, emoji)"
          @jump-to="jumpTo"
        />
      </template>
    </div>

    <p class="h-5 px-4 text-label-small text-n-slate-11">{{ typingLabel }}</p>
    <Composer
      :members="mentionable"
      :replying-to="replyingTo"
      :editing="editing"
      @send="handleSend"
      @save-edit="saveEdit"
      @cancel-reply="replyingTo = null"
      @cancel-edit="editing = null"
      @typing="typing => setTyping(activeRoomId, typing)"
    />
    <Dialog
      ref="deleteDialogRef"
      type="alert"
      :title="$t('INTERNAL_CHAT.DELETE_TITLE')"
      :description="$t('INTERNAL_CHAT.DELETE_DESCRIPTION')"
      :confirm-button-label="$t('INTERNAL_CHAT.DELETE')"
      width="sm"
      @confirm="confirmDelete"
    />
  </section>
</template>
