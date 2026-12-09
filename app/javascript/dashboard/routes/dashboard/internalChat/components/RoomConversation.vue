<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useIntervalFn } from '@vueuse/core';
import { useMapGetter } from 'dashboard/composables/store';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import Button from 'dashboard/components-next/button/Button.vue';
import MessageItem from './MessageItem.vue';
import Composer from './Composer.vue';

// The open room: header, messages, typing line and composer. Used by the chat page
// and by the floating chat window.
defineProps({
  compact: {
    type: Boolean,
    default: false,
  },
});

const TYPING_REFRESH_MS = 1000;

const { t } = useI18n();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');
const {
  messagesByRoom,
  activeRoomId,
  activeRoom,
  loadOlder,
  sendMessage,
  typingNames,
  setTyping,
} = useInternalChat();
const { isRegistered: isPhoneReady, call } = useSoftphone();

const messageListRef = ref(null);
const hasOlder = ref(true);
const clock = ref(Date.now());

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

const callColleague = () => {
  if (otherMember.value?.extension) call(otherMember.value.extension);
};

watch(activeRoomId, () => {
  hasOlder.value = true;
});

// Each new message or room replaces the array, so this also covers switching rooms
watch(messages, scrollToBottom, { immediate: true });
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
      class="flex flex-col flex-1 gap-4 overflow-y-auto"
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
</template>
