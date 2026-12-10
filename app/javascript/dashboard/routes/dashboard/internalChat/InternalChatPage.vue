<script setup>
import { onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute, useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import RoomList from './components/RoomList.vue';
import RoomConversation from './components/RoomConversation.vue';
import NewRoomDialog from './components/NewRoomDialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

const { t } = useI18n();
const route = useRoute();
const router = useRouter();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');
const {
  rooms,
  activeRoomId,
  activeRoom,
  fetchRooms,
  openRoom,
  startDirect,
  createGroup,
} = useInternalChat();

const newRoomDialogRef = ref(null);

const selectRoom = roomId => {
  router.push({ name: 'internal_chat_index', params: { roomId } });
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

watch(
  () => route.params.roomId,
  roomId => {
    openRoom(roomId ? Number(roomId) : null);
  },
  { immediate: true }
);

onMounted(() => {
  fetchRooms();
  store.dispatch('agents/get');
});

// Leaving the page means the room is no longer being read
onBeforeUnmount(() => {
  openRoom(null);
});
</script>

<template>
  <div class="flex w-full h-full min-h-0 bg-n-surface-1">
    <RoomList
      :rooms="rooms"
      :active-room-id="activeRoomId"
      class="max-md:!w-full max-md:border-e-0"
      :class="{ 'max-md:hidden': activeRoom }"
      @select="selectRoom"
      @new-direct="newRoomDialogRef.open('direct')"
      @new-group="newRoomDialogRef.open('group')"
    />

    <RoomConversation v-if="activeRoom">
      <template #start>
        <Button
          icon="i-lucide-arrow-left"
          ghost
          slate
          xs
          class="md:hidden"
          :aria-label="$t('INTERNAL_CHAT.BACK_TO_ROOMS')"
          @click="selectRoom(null)"
        />
      </template>
    </RoomConversation>

    <p v-else class="m-auto text-body-main text-n-slate-11 max-md:hidden">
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
