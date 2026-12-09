<script setup>
import { computed } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import format from 'date-fns/format';
import fromUnixTime from 'date-fns/fromUnixTime';
import { frontendURL } from 'dashboard/helper/URLHelper';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';

const props = defineProps({
  message: {
    type: Object,
    required: true,
  },
  isMine: {
    type: Boolean,
    default: false,
  },
});

const TIME_FORMAT = 'dd/MM HH:mm';

const accountId = useMapGetter('getCurrentAccountId');

const time = computed(() =>
  format(fromUnixTime(props.message.created_at), TIME_FORMAT)
);
const images = computed(() =>
  props.message.attachments.filter(file => file.thumbnail)
);
const files = computed(() =>
  props.message.attachments.filter(file => !file.thumbnail)
);
const conversationLink = computed(() =>
  frontendURL(
    `accounts/${accountId.value}/conversations/${props.message.shared_conversation.id}`
  )
);
</script>

<template>
  <div class="flex gap-2" :class="{ 'flex-row-reverse': isMine }">
    <Avatar
      v-if="!isMine"
      :name="message.sender?.name || ''"
      :src="message.sender?.thumbnail || ''"
      :size="28"
      rounded-full
    />
    <div
      class="flex flex-col gap-1 max-w-[70%]"
      :class="isMine ? 'items-end' : 'items-start'"
    >
      <span class="text-label-small text-n-slate-11">
        <template v-if="!isMine">{{ message.sender?.name }} · </template>
        {{ time }}
      </span>
      <p
        v-if="message.content"
        class="px-3 py-2 rounded-2xl text-body-main whitespace-pre-wrap break-words"
        :class="
          isMine ? 'bg-n-brand text-white' : 'bg-n-alpha-2 text-n-slate-12'
        "
      >
        {{ message.content }}
      </p>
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
    </div>
  </div>
</template>
