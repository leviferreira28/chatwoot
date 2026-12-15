<script setup>
// Small balloons under the Chat button for internal chat messages that arrive while the
// agent isn't looking at that room: who sent it and the start of it. A click opens the room.
defineProps({
  messages: {
    type: Array,
    default: () => [],
  },
});

const emit = defineEmits(['open', 'dismiss']);

const preview = message =>
  message.content?.trim() || (message.attachments?.length ? '📎' : '') || '';

const sender = message => message.sender?.name || '';
const isGroup = message => message.roomType && message.roomType !== 'direct';
</script>

<template>
  <div
    v-if="messages.length"
    class="fixed top-12 end-3 z-50 flex flex-col gap-2 w-72"
    aria-live="polite"
  >
    <div
      v-for="message in messages"
      :key="message.id"
      role="button"
      tabindex="0"
      class="relative flex flex-col gap-0.5 p-3 pe-7 rounded-xl bg-n-solid-2 outline outline-1 -outline-offset-1 outline-n-weak shadow-lg cursor-pointer hover:bg-n-solid-3 text-start"
      @click="emit('open', message)"
      @keydown.enter="emit('open', message)"
    >
      <span class="flex items-center gap-1.5 text-label-small text-n-slate-11">
        <span class="i-ph-chats-circle-duotone size-3.5 text-n-blue-11" />
        <span class="truncate">
          {{
            isGroup(message)
              ? $t('INTERNAL_CHAT.TOAST.IN_GROUP', {
                  name: sender(message),
                  group: message.roomName,
                })
              : sender(message)
          }}
        </span>
        <span
          v-if="message.mentionsMe"
          class="px-1 rounded bg-n-amber-3 text-n-amber-11 text-xxs"
        >
          {{ $t('INTERNAL_CHAT.TOAST.MENTION') }}
        </span>
      </span>
      <span class="text-body-main text-n-slate-12 line-clamp-2 break-words">
        {{ preview(message) }}
      </span>
      <button
        type="button"
        class="absolute top-2 end-2 grid place-content-center size-5 rounded text-n-slate-10 hover:text-n-slate-12 hover:bg-n-alpha-2"
        :aria-label="$t('INTERNAL_CHAT.TOAST.CLOSE')"
        @click.stop="emit('dismiss', message.id)"
      >
        <span class="i-lucide-x size-3.5" />
      </button>
    </div>
  </div>
</template>
