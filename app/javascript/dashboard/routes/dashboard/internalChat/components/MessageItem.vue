<script setup>
import { computed, ref } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import { frontendURL } from 'dashboard/helper/URLHelper';
import {
  QUICK_REACTIONS,
  messageParts,
} from 'dashboard/helper/internalChatMessages';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';

// One message of the internal chat, WhatsApp style: the quoted reply, text with links and
// @mentions, files (audio plays inline), the shared conversation card, reactions, the
// "editada" mark and, on our own messages, the ✓ / ✓✓ ticks. Hovering shows reply, react,
// edit and delete.
const props = defineProps({
  message: { type: Object, required: true },
  isMine: { type: Boolean, default: false },
  // First message of a run from the same person: shows the avatar and the name
  startsGroup: { type: Boolean, default: true },
  readState: { type: String, default: 'sent' },
  mentionNames: { type: Array, default: () => [] },
  highlighted: { type: Boolean, default: false },
});

const emit = defineEmits(['reply', 'react', 'edit', 'delete', 'jumpTo']);

const TIME_FORMAT = 'HH:mm';

const accountId = useMapGetter('getCurrentAccountId');
const currentUserId = useMapGetter('getCurrentUserID');
const showReactions = ref(false);

const time = computed(() =>
  format(fromUnixTime(props.message.created_at), TIME_FORMAT)
);
const images = computed(() =>
  props.message.attachments.filter(file => file.thumbnail)
);
const audios = computed(() =>
  props.message.attachments.filter(file =>
    file.content_type?.startsWith('audio/')
  )
);
const files = computed(() =>
  props.message.attachments.filter(
    file => !file.thumbnail && !file.content_type?.startsWith('audio/')
  )
);
const parts = computed(() =>
  messageParts(props.message.content, props.mentionNames)
);
const mentionsMe = computed(() =>
  (props.message.mentioned_user_ids || []).includes(currentUserId.value)
);
const reactions = computed(() =>
  Object.entries(props.message.reactions || {}).map(([emoji, userIds]) => ({
    emoji,
    count: userIds.length,
    mine: userIds.includes(currentUserId.value),
  }))
);
const conversationLink = computed(() =>
  frontendURL(
    `accounts/${accountId.value}/conversations/${props.message.shared_conversation.id}`
  )
);

const react = emoji => {
  showReactions.value = false;
  emit('react', emoji);
};
</script>

<template>
  <div
    :id="`internal-message-${message.id}`"
    class="group/message flex gap-2 rounded-lg transition-colors"
    :class="[
      isMine ? 'flex-row-reverse' : '',
      startsGroup ? 'mt-3' : 'mt-0.5',
      highlighted ? 'bg-n-amber-9/15' : '',
    ]"
  >
    <div v-if="!isMine" class="w-7 flex-shrink-0">
      <Avatar
        v-if="startsGroup"
        :name="message.sender?.name || ''"
        :src="message.sender?.thumbnail || ''"
        :size="28"
        rounded-full
      />
    </div>
    <div
      class="relative flex flex-col gap-1 max-w-[75%] min-w-0"
      :class="isMine ? 'items-end' : 'items-start'"
    >
      <span
        v-if="startsGroup && !isMine"
        class="text-label-small font-medium text-n-slate-11"
      >
        {{ message.sender?.name }}
      </span>

      <p
        v-if="message.deleted"
        class="flex items-center gap-1 px-3 py-2 mb-0 rounded-2xl italic text-body-main text-n-slate-10 bg-n-alpha-1"
      >
        <span class="i-lucide-ban size-3.5" />
        {{ $t('INTERNAL_CHAT.DELETED') }}
      </p>
      <div
        v-else-if="message.content || message.reply_to"
        class="flex flex-col gap-1 px-3 py-2 rounded-2xl text-body-main"
        :class="[
          isMine ? 'bg-n-brand text-white' : 'bg-n-alpha-2 text-n-slate-12',
          mentionsMe && !isMine ? 'outline outline-2 outline-n-amber-9' : '',
        ]"
      >
        <button
          v-if="message.reply_to"
          type="button"
          class="flex flex-col px-2 py-1 rounded-lg text-start border-s-4"
          :class="
            isMine
              ? 'bg-white/15 border-white/60'
              : 'bg-n-alpha-2 border-n-brand'
          "
          @click="emit('jumpTo', message.reply_to.id)"
        >
          <span class="text-label-small font-medium">
            {{ message.reply_to.sender_name }}
          </span>
          <span class="text-label-small line-clamp-2 opacity-80">
            {{
              message.reply_to.deleted
                ? $t('INTERNAL_CHAT.DELETED')
                : message.reply_to.content || $t('INTERNAL_CHAT.ATTACHMENT')
            }}
          </span>
        </button>
        <span
          v-if="message.content"
          class="whitespace-pre-wrap break-words [overflow-wrap:anywhere]"
        >
          <template v-for="(part, index) in parts" :key="index">
            <a
              v-if="part.type === 'link'"
              :href="part.value"
              target="_blank"
              rel="noopener noreferrer"
              class="underline"
              >{{ part.value }}</a
            ><strong v-else-if="part.type === 'mention'">{{
              part.value
            }}</strong
            ><template v-else>{{ part.value }}</template>
          </template>
        </span>
      </div>

      <template v-if="!message.deleted">
        <div v-if="images.length" class="flex flex-wrap gap-1">
          <a
            v-for="image in images"
            :key="image.id"
            :href="image.url"
            target="_blank"
            rel="noopener noreferrer"
          >
            <img
              :src="image.thumbnail"
              :alt="image.filename"
              class="max-h-48 rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
            />
          </a>
        </div>
        <audio
          v-for="audio in audios"
          :key="audio.id"
          :src="audio.url"
          controls
          preload="metadata"
          class="h-10 max-w-64"
        />
        <a
          v-for="file in files"
          :key="file.id"
          :href="file.url"
          target="_blank"
          rel="noopener noreferrer"
          class="flex items-center gap-2 px-3 py-2 rounded-lg bg-n-alpha-1 text-body-main text-n-slate-12 hover:underline"
        >
          <span class="i-lucide-paperclip size-4 flex-shrink-0" />
          <span class="truncate">{{ file.filename }}</span>
        </a>
        <router-link
          v-if="message.shared_conversation"
          :to="conversationLink"
          class="flex flex-col gap-0.5 px-3 py-2 rounded-lg outline outline-1 -outline-offset-1 outline-n-weak bg-n-surface-1 hover:bg-n-alpha-1"
        >
          <span class="flex items-center gap-1 text-body-main text-n-slate-12">
            <span class="i-lucide-message-square size-4" />
            {{
              $t('INTERNAL_CHAT.CONVERSATION_CARD', {
                id: message.shared_conversation.id,
              })
            }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ message.shared_conversation.contact_name }} ·
            {{ message.shared_conversation.inbox_name }}
          </span>
        </router-link>
      </template>

      <div v-if="reactions.length" class="flex flex-wrap gap-1 -mt-0.5">
        <button
          v-for="reaction in reactions"
          :key="reaction.emoji"
          type="button"
          class="flex items-center gap-0.5 px-1.5 rounded-full text-label-small outline outline-1"
          :class="
            reaction.mine
              ? 'bg-n-brand/10 outline-n-brand text-n-slate-12'
              : 'bg-n-solid-1 outline-n-weak text-n-slate-11'
          "
          @click="emit('react', reaction.emoji)"
        >
          {{ reaction.emoji }}
          <span class="tabular-nums">{{ reaction.count }}</span>
        </button>
      </div>

      <span
        class="flex items-center gap-1 text-label-small text-n-slate-10 tabular-nums"
      >
        <span v-if="message.edited_at && !message.deleted">
          {{ $t('INTERNAL_CHAT.EDITED') }} ·
        </span>
        {{ time }}
        <span
          v-if="isMine && !message.deleted"
          v-tooltip.top="
            readState === 'read'
              ? $t('INTERNAL_CHAT.SEEN')
              : $t('INTERNAL_CHAT.SENT')
          "
          class="size-4"
          :class="
            readState === 'read'
              ? 'i-lucide-check-check text-n-blue-10'
              : 'i-lucide-check'
          "
        />
      </span>

      <div
        v-if="!message.deleted"
        class="absolute top-0 z-10 hidden items-center gap-0.5 p-0.5 rounded-lg bg-n-solid-1 shadow outline outline-1 outline-n-weak group-hover/message:flex"
        :class="isMine ? 'end-full me-1' : 'start-full ms-1'"
      >
        <button
          v-tooltip.top="$t('INTERNAL_CHAT.REPLY')"
          type="button"
          class="grid place-content-center size-6 rounded-md text-n-slate-11 hover:bg-n-alpha-2"
          :aria-label="$t('INTERNAL_CHAT.REPLY')"
          @click="emit('reply')"
        >
          <span class="i-lucide-reply size-3.5" />
        </button>
        <button
          v-tooltip.top="$t('INTERNAL_CHAT.REACT')"
          type="button"
          class="grid place-content-center size-6 rounded-md text-n-slate-11 hover:bg-n-alpha-2"
          :aria-label="$t('INTERNAL_CHAT.REACT')"
          @click="showReactions = !showReactions"
        >
          <span class="i-lucide-smile-plus size-3.5" />
        </button>
        <template v-if="isMine">
          <button
            v-if="message.content"
            v-tooltip.top="$t('INTERNAL_CHAT.EDIT')"
            type="button"
            class="grid place-content-center size-6 rounded-md text-n-slate-11 hover:bg-n-alpha-2"
            :aria-label="$t('INTERNAL_CHAT.EDIT')"
            @click="emit('edit')"
          >
            <span class="i-lucide-pencil size-3.5" />
          </button>
          <button
            v-tooltip.top="$t('INTERNAL_CHAT.DELETE')"
            type="button"
            class="grid place-content-center size-6 rounded-md text-n-ruby-11 hover:bg-n-alpha-2"
            :aria-label="$t('INTERNAL_CHAT.DELETE')"
            @click="emit('delete')"
          >
            <span class="i-lucide-trash-2 size-3.5" />
          </button>
        </template>
        <div
          v-if="showReactions"
          class="absolute top-full mt-1 flex gap-0.5 p-1 rounded-full bg-n-solid-1 shadow-lg outline outline-1 outline-n-weak"
          :class="isMine ? 'end-0' : 'start-0'"
        >
          <button
            v-for="emoji in QUICK_REACTIONS"
            :key="emoji"
            type="button"
            class="grid place-content-center size-7 rounded-full text-lg hover:bg-n-alpha-2"
            @click="react(emoji)"
          >
            {{ emoji }}
          </button>
        </div>
      </div>
    </div>
  </div>
</template>
