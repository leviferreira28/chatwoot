<script setup>
import { computed } from 'vue';
import { useMessageFormatter } from 'shared/composables/useMessageFormatter';
import {
  LONG_WAIT_MINUTES,
  formatMinutes,
  minutesSince,
} from 'dashboard/helper/liveMonitor';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';

// One open conversation on the monitor, laid out like the chat list: contact photo and name, wait,
// latest message and where it sits (team and agent)
const props = defineProps({
  conversation: {
    type: Object,
    required: true,
  },
  now: {
    type: Number,
    required: true,
  },
  subtitle: {
    type: String,
    default: '',
  },
  selected: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['select']);

const waitMinutes = computed(() =>
  minutesSince(props.conversation.waiting_since, props.now)
);
const lastMessage = computed(() => props.conversation.last_message);
// Like the chat list: the formatting marks (**bold**, _italic_) don't show as text
const { getPlainText } = useMessageFormatter();
const lastMessageText = computed(() =>
  getPlainText(lastMessage.value?.content || '').trim()
);
</script>

<template>
  <div
    class="flex items-start gap-3 px-3 py-2.5 border-b border-n-weak last:border-b-0 hover:bg-n-alpha-1"
    :class="{ 'bg-n-alpha-2': selected }"
  >
    <button
      type="button"
      class="flex items-start flex-1 min-w-0 gap-3 text-start"
      @click="emit('select', conversation.id)"
    >
      <Avatar
        :name="conversation.contact_name"
        :src="conversation.contact_thumbnail"
        :size="32"
        rounded-full
      />
      <span class="flex flex-col flex-1 min-w-0 gap-0.5">
        <span class="flex items-center justify-between gap-2">
          <span class="text-body-main font-medium text-n-slate-12 truncate">
            {{ conversation.contact_name }}
            <span class="font-normal text-n-slate-10">
              #{{ conversation.id }}
            </span>
          </span>
          <span
            v-if="conversation.waiting_since"
            class="flex-shrink-0 text-label-small tabular-nums"
            :class="
              waitMinutes >= LONG_WAIT_MINUTES
                ? 'text-n-ruby-11'
                : 'text-n-amber-11'
            "
          >
            {{
              $t('SUPERVISION.CONVERSATIONS.WAITING', {
                time: formatMinutes(waitMinutes),
              })
            }}
          </span>
        </span>
        <span
          v-if="lastMessage"
          class="flex items-center gap-1 text-label-small text-n-slate-11 min-w-0"
        >
          <span
            v-if="!lastMessage.incoming"
            class="i-lucide-reply size-3 flex-shrink-0"
          />
          <span
            v-if="lastMessage.attachment_type"
            class="i-lucide-paperclip size-3 flex-shrink-0"
          />
          <span class="truncate">
            {{
              lastMessageText ||
              $t('SUPERVISION.WATCH.ATTACHMENT', {
                type: lastMessage.attachment_type,
              })
            }}
          </span>
        </span>
        <span v-if="subtitle" class="text-label-small text-n-slate-10 truncate">
          {{ subtitle }}
        </span>
      </span>
    </button>
    <slot name="actions" />
  </div>
</template>
