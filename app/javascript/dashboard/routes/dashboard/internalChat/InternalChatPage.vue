<script setup>
import { computed, nextTick, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useRoute, useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import Button from 'dashboard/components-next/button/Button.vue';
import RoomList from './components/RoomList.vue';
import MessageItem from './components/MessageItem.vue';
import Composer from './components/Composer.vue';
import NewRoomDialog from './components/NewRoomDialog.vue';

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');
const {
  rooms,
  messagesByRoom,
  activeRoomId,
  activeRoom,
  fetchRooms,
  openRoom,
  loadOlder,
  sendMessage,
  startDirect,
  createGroup,
  typingNames,
  setTyping,
} = useInternalChat();
const { isRegistered: isPhoneReady, call } = useSoftphone();

const messageListRef = ref(null);
const newRoomDialogRef = ref(null);
const hasOlder = ref(true);
const clock = ref(Date.now());

const TYPING_REFRESH_MS = 1000;
useIntervalFn(() => {
  clock.value = Date.now();
}, TYPING_REFRESH_MS);

const messages = computed(() => messagesByRoom.value[activeRoomId.value] || []);

const agentById = id => agents.value.find(agent => agent.id === id);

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

const selectRoom = roomId => {
  router.push({ name: 'internal_chat_index', params: { roomId } });
};

const showOlder = async () => {
  const loaded = await loadOlder(activeRoomId.value);
  hasOlder.value = loaded > 0;
};

const handleSend = async ({ payload, resolve, reject }) => {
  try {
    await sendMessage(activeRoomId.value, payload);
    resolve();
    scrollToBottom();
  } catch (error) {
    reject(error);
  }
};

const handleCreateDirect = async userId => {
  try {
    const room = await startDirect(userId);
    newRoomDialogRef.value.close();
    selectRoom(room.id);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.CREATE_ERROR'));
  }
};

const handleCreateGroup = async payload => {
  try {
    const room = await createGroup(payload);
    newRoomDialogRef.value.close();
    selectRoom(room.id);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.CREATE_ERROR'));
  }
};

const callColleague = () => {
  if (otherMember.value?.extension) call(otherMember.value.extension);
};

watch(
  () => route.params.roomId,
  async roomId => {
    hasOlder.value = true;
    await openRoom(roomId ? Number(roomId) : null);
    scrollToBottom();
  },
  { immediate: true }
);

watch(() => messages.value.length, scrollToBottom);

onMounted(() => {
  fetchRooms();
  store.dispatch('agents/get');
});
</script>

<template>
  <div class="flex w-full h-full min-h-0 bg-n-surface-1">
    <RoomList
      :rooms="rooms"
      :active-room-id="activeRoomId"
      @select="selectRoom"
      @new-direct="newRoomDialogRef.open('direct')"
      @new-group="newRoomDialogRef.open('group')"
    />

    <section v-if="activeRoom" class="flex flex-col flex-1 min-w-0 min-h-0">
      <header
        class="flex items-center justify-between gap-3 px-4 py-3 border-b border-n-weak"
      >
        <div class="flex flex-col min-w-0">
          <h1 class="text-heading-2 text-n-slate-12 truncate">
            {{ roomTitle }}
          </h1>
          <span class="text-label-small text-n-slate-11">{{ subtitle }}</span>
        </div>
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
        ref="messageListRef"
        class="flex flex-col flex-1 gap-4 px-4 py-4 overflow-y-auto"
      >
        <Button
          v-if="hasOlder && messages.length"
          :label="$t('INTERNAL_CHAT.LOAD_OLDER')"
          link
          sm
          class="self-center"
          @click="showOlder"
        />
        <p
          v-if="!messages.length"
          class="m-auto text-body-main text-n-slate-11"
        >
          {{ $t('INTERNAL_CHAT.NO_MESSAGES') }}
        </p>
        <MessageItem
          v-for="message in messages"
          :key="message.id"
          :message="message"
          :is-mine="message.sender?.id === currentUserId"
        />
      </div>

      <p class="h-5 px-4 text-label-small text-n-slate-11">{{ typingLabel }}</p>
      <Composer
        @send="handleSend"
        @typing="typing => setTyping(activeRoomId, typing)"
      />
    </section>

    <p v-else class="m-auto text-body-main text-n-slate-11">
      {{ $t('INTERNAL_CHAT.SELECT_ROOM') }}
    </p>

    <NewRoomDialog
      ref="newRoomDialogRef"
      :agents="agents"
      :current-user-id="currentUserId"
      @create-direct="handleCreateDirect"
      @create-group="handleCreateGroup"
    />
  </div>
</template>
