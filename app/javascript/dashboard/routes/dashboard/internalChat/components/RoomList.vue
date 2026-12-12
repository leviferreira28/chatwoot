<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  rooms: {
    type: Array,
    required: true,
  },
  activeRoomId: {
    type: Number,
    default: null,
  },
  compact: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['select', 'newDirect', 'newGroup']);

const { t } = useI18n();
const search = ref('');

const roomLabel = room =>
  room.room_type === 'general' ? t('INTERNAL_CHAT.GENERAL') : room.name;

const preview = room => {
  const message = room.last_message;
  if (!message) return '';
  if (message.deleted) return t('INTERNAL_CHAT.DELETED');
  if (message.content) return message.content;
  if (message.shared_conversation) {
    return t('INTERNAL_CHAT.CONVERSATION_CARD', {
      id: message.shared_conversation.id,
    });
  }
  return t('INTERNAL_CHAT.ATTACHMENT');
};

const filteredRooms = computed(() => {
  const term = search.value.trim().toLowerCase();
  if (!term) return props.rooms;
  return props.rooms.filter(room =>
    roomLabel(room).toLowerCase().includes(term)
  );
});
</script>

<template>
  <aside
    class="flex flex-col min-h-0"
    :class="compact ? 'flex-1 w-full' : 'w-80 border-e border-n-weak'"
  >
    <div class="flex items-center gap-2 p-3">
      <input
        v-model="search"
        type="search"
        class="!mb-0 flex-1"
        :placeholder="$t('INTERNAL_CHAT.SEARCH')"
      />
      <Button
        v-tooltip.top="$t('INTERNAL_CHAT.NEW_DIRECT')"
        icon="i-lucide-message-circle-plus"
        slate
        faded
        sm
        @click="emit('newDirect')"
      />
      <Button
        v-tooltip.top="$t('INTERNAL_CHAT.NEW_GROUP')"
        icon="i-lucide-users"
        slate
        faded
        sm
        @click="emit('newGroup')"
      />
    </div>
    <p
      v-if="!filteredRooms.length"
      class="px-4 py-6 text-body-main text-n-slate-11"
    >
      {{ $t('INTERNAL_CHAT.EMPTY_ROOMS') }}
    </p>
    <ul class="flex-1 overflow-y-auto">
      <li v-for="room in filteredRooms" :key="room.id">
        <button
          type="button"
          class="flex items-center gap-3 w-full px-3 py-2.5 text-start hover:bg-n-alpha-1"
          :class="{ 'bg-n-alpha-2': room.id === activeRoomId }"
          @click="emit('select', room.id)"
        >
          <span
            v-if="room.room_type === 'general'"
            class="grid place-content-center size-8 rounded-full bg-n-brand/10 text-n-brand"
          >
            <span class="i-lucide-megaphone size-4" />
          </span>
          <span
            v-else-if="room.room_type === 'group'"
            class="grid place-content-center size-8 rounded-full bg-n-slate-3 text-n-slate-11"
          >
            <span class="i-lucide-users size-4" />
          </span>
          <Avatar v-else :name="room.name" :size="32" rounded-full />
          <span class="flex flex-col flex-1 min-w-0">
            <span class="text-body-main text-n-slate-12 truncate">
              {{ roomLabel(room) }}
            </span>
            <span class="text-label-small text-n-slate-11 truncate">
              {{ preview(room) }}
            </span>
          </span>
          <span
            v-if="room.mentioned"
            v-tooltip.left="$t('INTERNAL_CHAT.MENTIONED')"
            class="size-5 grid place-content-center rounded-full bg-n-amber-9 text-white"
          >
            <span class="i-lucide-at-sign size-3" />
          </span>
          <span
            v-if="room.unread_count"
            class="min-w-5 h-5 px-1.5 grid place-content-center rounded-full bg-n-brand text-white text-label-small"
          >
            {{ room.unread_count }}
          </span>
        </button>
      </li>
    </ul>
  </aside>
</template>
