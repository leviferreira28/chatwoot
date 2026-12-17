<script setup>
import { computed } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import { messageStamp } from 'shared/helpers/timeHelper';
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import ConversationProtocol from 'dashboard/components-next/Conversation/ConversationProtocol.vue';

const props = defineProps({
  conversation: { type: Object, required: true },
});

const inboxGetter = useMapGetter('inboxes/getInbox');
const conversationLabelsGetter = useMapGetter(
  'conversationLabels/getConversationLabels'
);
const allLabels = useMapGetter('labels/getLabels');

const inbox = computed(() => inboxGetter.value(props.conversation.inbox_id));
const assigneeName = computed(() => props.conversation.meta?.assignee?.name);
const teamName = computed(() => props.conversation.meta?.team?.name);
const startedAt = computed(() =>
  props.conversation.created_at
    ? messageStamp(props.conversation.created_at, 'dd/MM/yyyy HH:mm')
    : ''
);

const labels = computed(() => {
  const titles = conversationLabelsGetter.value(props.conversation.id) || [];
  return titles.map(title => {
    const label = allLabels.value.find(item => item.title === title);
    return { title, color: label?.color || '#8a8f98' };
  });
});
</script>

<template>
  <div
    class="mx-2 mb-3 p-3 rounded-xl outline outline-1 outline-n-weak bg-n-solid-2 flex flex-col gap-2 text-sm"
  >
    <div class="flex items-center justify-between gap-2">
      <span class="font-semibold text-n-slate-12">
        {{ $t('CONVERSATION_SIDEBAR.SUMMARY.TITLE') }}
      </span>
      <span class="text-xs text-n-slate-10">{{ `#${conversation.id}` }}</span>
    </div>
    <div class="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1.5 text-xs">
      <span class="text-n-slate-10">
        {{ $t('CONVERSATION_SIDEBAR.SUMMARY.STARTED') }}
      </span>
      <span class="text-n-slate-12 truncate">{{ startedAt }}</span>

      <ConversationProtocol :chat="conversation" />

      <span class="text-n-slate-10">
        {{ $t('CONVERSATION_SIDEBAR.SUMMARY.CHANNEL') }}
      </span>
      <span class="flex items-center min-w-0 gap-1 text-n-slate-12">
        <ChannelIcon
          v-if="inbox.id"
          :inbox="inbox"
          class="size-3.5 flex-shrink-0"
        />
        <span class="truncate">{{ inbox.name }}</span>
      </span>

      <span class="text-n-slate-10">
        {{ $t('CONVERSATION_SIDEBAR.SUMMARY.AGENT') }}
      </span>
      <span class="text-n-slate-12 truncate">
        {{ assigneeName || $t('CONVERSATION_SIDEBAR.SUMMARY.NONE') }}
      </span>

      <template v-if="teamName">
        <span class="text-n-slate-10">
          {{ $t('CONVERSATION_SIDEBAR.SUMMARY.TEAM') }}
        </span>
        <span class="flex items-center min-w-0 gap-1 text-n-slate-12">
          <Icon icon="i-lucide-users" class="size-3.5 flex-shrink-0" />
          <span class="truncate">{{ teamName }}</span>
        </span>
      </template>
    </div>
    <div v-if="labels.length" class="flex flex-wrap gap-1">
      <span
        v-for="label in labels"
        :key="label.title"
        class="inline-flex items-center gap-1 px-1.5 py-px rounded-md bg-n-alpha-2 text-xxs text-n-slate-12"
      >
        <svg class="size-2 flex-shrink-0" viewBox="0 0 8 8">
          <circle cx="4" cy="4" r="4" :fill="label.color" />
        </svg>
        {{ label.title }}
      </span>
    </div>
  </div>
</template>
