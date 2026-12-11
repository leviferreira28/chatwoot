<script setup>
import { computed, ref, watch } from 'vue';
import { getLastMessage } from 'dashboard/helper/conversationHelper';
import Avatar from 'next/avatar/Avatar.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import MessagePreview from './MessagePreview.vue';
import TimeAgo from 'dashboard/components/ui/TimeAgo.vue';
import CardLabels from './conversationCardComponents/CardLabels.vue';
import CardPriorityIcon from 'dashboard/components-next/Conversation/ConversationCard/CardPriorityIcon.vue';
import UnreadBadge from 'dashboard/components-next/Conversation/ConversationCard/UnreadBadge.vue';
import SLACardLabel from './components/SLACardLabel.vue';
import VoiceCallStatus from './VoiceCallStatus.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';
import { useConversationMarks } from 'dashboard/composables/useConversationMarks';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { conversationHold } from 'dashboard/helper/conversationHold';
import AdReferralBadge from './tools/AdReferralBadge.vue';

const props = defineProps({
  chat: { type: Object, required: true },
  currentContact: { type: Object, required: true },
  assignee: { type: Object, default: () => ({}) },
  inbox: { type: Object, default: () => ({}) },
  selected: { type: Boolean, default: false },
  isActiveChat: { type: Boolean, default: false },
  showAssignee: { type: Boolean, default: false },
  showInboxName: { type: Boolean, default: false },
  hideThumbnail: { type: Boolean, default: false },
  compact: { type: Boolean, default: false },
  canClose: { type: Boolean, default: false },
});

const emit = defineEmits([
  'click',
  'contextmenu',
  'selectConversation',
  'deSelectConversation',
  'togglePin',
  'toggleRead',
  'closeConversation',
]);

const hovered = ref(false);
const { isPinned, isStarred, toggleStar } = useConversationMarks();
const { isAdmin } = useAdmin();
const showCloseButton = computed(
  () => props.canClose && isAdmin.value && props.chat.status !== 'resolved'
);

const pinned = computed(() => isPinned(props.chat.id));
const hold = computed(() => conversationHold(props.chat));
const starred = computed(() => isStarred(props.chat.id));
const teamName = computed(() => props.chat.meta?.team?.name);

const unreadCount = computed(() => props.chat.unread_count);
const hasUnread = computed(() => unreadCount.value > 0);
const lastMessageInChat = computed(() => getLastMessage(props.chat));

const voiceCallData = computed(() => {
  const last = lastMessageInChat.value;
  if (last?.content_type !== 'voice_call' || !last.call) {
    return { status: null, direction: null };
  }
  return {
    status: last.call.status,
    direction: last.call.direction === 'outgoing' ? 'outbound' : 'inbound',
  };
});

const showMetaSection = computed(() => {
  return (
    props.showInboxName ||
    teamName.value ||
    (props.showAssignee && props.assignee.name) ||
    props.chat.priority
  );
});

const isAIAssignee = computed(() =>
  ['AgentBot', 'Captain::Assistant'].includes(props.chat?.meta?.assignee_type)
);

const hasSlaPolicyId = computed(
  () => props.chat?.applied_sla?.id && !props.currentContact?.blocked
);

const showLabelsSection = computed(() => {
  return props.chat.labels?.length > 0 || hasSlaPolicyId.value;
});

const messagePreviewClass = computed(() => {
  return [
    hasUnread.value ? 'font-medium text-n-slate-12' : 'text-n-slate-11',
    !props.compact && hasUnread.value ? 'ltr:pr-4 rtl:pl-4' : '',
    props.compact && hasUnread.value ? 'ltr:pr-6 rtl:pl-6' : '',
  ];
});

const onThumbnailHover = () => {
  hovered.value = !props.hideThumbnail;
};

const onThumbnailLeave = () => {
  hovered.value = false;
};

const onSelectConversation = checked => {
  if (checked) {
    emit('selectConversation', props.chat.id, props.inbox.id);
  } else {
    emit('deSelectConversation', props.chat.id, props.inbox.id);
  }
};

const selectedModel = computed({
  get: () => props.selected,
  set: value => onSelectConversation(value),
});

watch(
  () => props.chat.id,
  () => {
    hovered.value = false;
  }
);
</script>

<template>
  <div
    class="relative flex items-start flex-grow-0 flex-shrink-0 w-auto max-w-full py-0 cursor-pointer conversation border-b border-n-slate-3 hover:border-n-surface-1 hover:bg-n-alpha-1 dark:hover:bg-n-alpha-3 group hover:z-[1] before:content-[none] before:absolute before:-top-px before:inset-x-0 before:h-px before:bg-n-surface-1 before:pointer-events-none hover:before:content-['']"
    :class="{
      'active animate-card-select bg-n-brand/10 !border-n-surface-1 shadow-[inset_0.1875rem_0_0_0] shadow-n-brand':
        isActiveChat,
      'selected bg-n-slate-2 !border-n-surface-1': selected,
      'px-0': compact,
      'px-3': !compact,
    }"
    data-tour="conversation-card"
    @click="$emit('click', $event)"
    @contextmenu="$emit('contextmenu', $event)"
  >
    <div
      class="relative"
      @mouseenter="onThumbnailHover"
      @mouseleave="onThumbnailLeave"
    >
      <Avatar
        v-if="!hideThumbnail"
        :name="currentContact.name"
        :src="currentContact.thumbnail"
        :size="40"
        :status="currentContact.availability_status"
        :class="!showMetaSection ? 'mt-3' : 'mt-7'"
        hide-offline-status
      >
        <template #overlay="{ size }">
          <label
            v-if="hovered || selected"
            class="flex items-center justify-center rounded-full cursor-pointer absolute inset-0 z-10 backdrop-blur-[2px]"
            :style="{ width: `${size}px`, height: `${size}px` }"
            @click.stop
          >
            <Checkbox v-model="selectedModel" />
          </label>
          <span
            v-if="inbox.channel_type"
            v-tooltip.top="inbox.name"
            class="absolute -bottom-1 -end-1 z-[5] grid place-content-center size-[1.125rem] rounded-full bg-n-solid-1 ring-1 ring-n-weak"
          >
            <ChannelIcon :inbox="inbox" use-brand-icon class="size-3" />
          </span>
          <span
            v-if="inbox.hybrid_mode"
            v-tooltip.top="$t('CHAT_LIST.HYBRID_MODE')"
            class="absolute -top-1 -end-1 z-[5] grid place-content-center size-[1.125rem] rounded-full bg-n-iris-9 text-white ring-1 ring-n-solid-1"
          >
            <span class="i-lucide-shuffle size-2.5" />
          </span>
        </template>
      </Avatar>
    </div>
    <div class="px-0 py-3 flex-1 min-w-0 border-line">
      <div
        v-if="showMetaSection"
        class="flex items-center min-w-0 gap-1"
        :class="{
          'ltr:ml-2 rtl:mr-2': !compact,
          'mx-2': compact,
        }"
      >
        <div class="flex items-center flex-1 min-w-0 gap-1">
          <span
            v-if="showInboxName"
            :title="inbox.name"
            class="inline-flex items-center min-w-0 gap-0.5 px-1.5 py-px rounded-md bg-n-blue-3 text-n-blue-11 text-xxs font-medium"
          >
            <ChannelIcon :inbox="inbox" class="size-3 flex-shrink-0" />
            <span class="truncate">{{ inbox.name }}</span>
          </span>
          <span
            v-if="teamName"
            :title="teamName"
            class="inline-flex items-center min-w-0 gap-0.5 px-1.5 py-px rounded-md bg-n-teal-3 text-n-teal-11 text-xxs font-medium"
          >
            <Icon icon="i-lucide-users" class="size-3 flex-shrink-0" />
            <span class="truncate">{{ teamName }}</span>
          </span>
        </div>
        <div
          class="flex items-baseline gap-2 flex-shrink-0"
          :class="{
            'flex-1 justify-end': !showInboxName && !teamName,
          }"
        >
          <span
            v-if="showAssignee && assignee.name"
            :title="assignee.name"
            class="inline-flex items-center min-w-0 max-w-[8rem] gap-0.5 px-1.5 py-px rounded-md bg-n-slate-4 text-n-slate-12 text-xxs font-medium"
          >
            <Icon
              :icon="isAIAssignee ? 'i-lucide-bot' : 'i-lucide-user-round'"
              class="size-3 flex-shrink-0"
            />
            <span class="truncate">{{ assignee.name }}</span>
          </span>
          <CardPriorityIcon
            :priority="chat.priority"
            class="flex-shrink-0 !size-3.5"
          />
        </div>
      </div>
      <h4
        class="conversation--user text-sm my-0 mx-2 capitalize pt-0.5 text-ellipsis overflow-hidden whitespace-nowrap flex-1 min-w-0 ltr:pr-16 rtl:pl-16 text-n-slate-12"
        :class="hasUnread ? 'font-semibold' : 'font-medium'"
      >
        {{ currentContact.name }}
      </h4>
      <VoiceCallStatus
        v-if="voiceCallData.status"
        key="voice-status-row"
        :status="voiceCallData.status"
        :direction="voiceCallData.direction"
        :message-preview-class="messagePreviewClass"
      />
      <MessagePreview
        v-else-if="lastMessageInChat"
        key="message-preview"
        :message="lastMessageInChat"
        class="my-0 mx-2 leading-6 h-6 flex-1 min-w-0 text-sm"
        :class="messagePreviewClass"
      />
      <p
        v-else
        key="no-messages"
        class="text-n-slate-11 text-sm my-0 mx-2 leading-6 h-6 flex-1 min-w-0 overflow-hidden text-ellipsis whitespace-nowrap"
        :class="messagePreviewClass"
      >
        <fluent-icon
          size="16"
          class="-mt-0.5 align-middle inline-block text-n-slate-10"
          icon="info"
        />
        <span class="mx-0.5">
          {{ $t(`CHAT_LIST.NO_MESSAGES`) }}
        </span>
      </p>
      <div
        class="absolute flex flex-col ltr:right-3 rtl:left-3"
        :class="showMetaSection ? 'top-8' : 'top-4'"
      >
        <span
          class="flex items-center gap-1 ml-auto font-normal leading-4 text-xxs"
        >
          <span class="hidden items-center gap-1 group-hover:flex">
            <button
              type="button"
              class="flex items-center text-n-slate-10 hover:text-n-slate-12"
              :title="
                pinned
                  ? $t('CONVERSATION.CARD_CONTEXT_MENU.UNPIN')
                  : $t('CONVERSATION.CARD_CONTEXT_MENU.PIN')
              "
              @click.stop="emit('togglePin')"
            >
              <Icon
                :icon="pinned ? 'i-ri-unpin-line' : 'i-ri-pushpin-2-line'"
                class="size-3.5"
              />
            </button>
            <button
              type="button"
              class="flex items-center text-n-slate-10 hover:text-n-slate-12"
              :title="
                hasUnread
                  ? $t('CONVERSATION.CARD_CONTEXT_MENU.MARK_AS_READ')
                  : $t('CONVERSATION.CARD_CONTEXT_MENU.MARK_AS_UNREAD')
              "
              @click.stop="emit('toggleRead')"
            >
              <Icon
                :icon="hasUnread ? 'i-lucide-mail-open' : 'i-lucide-mail'"
                class="size-3.5"
              />
            </button>
            <button
              v-if="showCloseButton"
              type="button"
              class="flex items-center text-n-ruby-9 hover:text-n-ruby-11"
              :title="$t('CONVERSATION.CLOSE_DIALOG.BUTTON')"
              @click.stop="emit('closeConversation')"
            >
              <Icon icon="i-lucide-circle-x" class="size-3.5" />
            </button>
          </span>
          <AdReferralBadge :conversation="chat" icon-only />
          <span
            v-if="hold"
            class="flex items-center text-n-amber-11"
            :title="$t('CONVERSATION_HOLD.CARD', { reason: hold.reason })"
          >
            <Icon icon="i-lucide-circle-pause" class="size-3.5" />
          </span>
          <Icon
            v-if="pinned"
            icon="i-ri-pushpin-2-fill"
            class="size-3 text-n-slate-10 group-hover:hidden"
          />
          <button
            type="button"
            class="flex items-center"
            :class="starred ? '' : 'opacity-0 group-hover:opacity-100'"
            :title="
              starred
                ? $t('CONVERSATION.CARD_CONTEXT_MENU.UNSTAR')
                : $t('CONVERSATION.CARD_CONTEXT_MENU.STAR')
            "
            @click.stop="toggleStar(chat.id)"
          >
            <Icon
              :icon="starred ? 'i-ri-star-fill' : 'i-ri-star-line'"
              class="size-3.5"
              :class="starred ? 'text-n-amber-9' : 'text-n-slate-10'"
            />
          </button>
          <TimeAgo
            :last-activity-timestamp="chat.timestamp"
            :created-at-timestamp="chat.created_at"
            :conversation-id="chat.id"
          />
        </span>
        <UnreadBadge
          v-if="hasUnread"
          :count="unreadCount"
          class="ltr:ml-auto rtl:mr-auto mt-1"
        />
      </div>
      <CardLabels
        v-if="showLabelsSection"
        :conversation-labels="chat.labels"
        class="mt-0.5 mx-2 mb-0"
      >
        <template v-if="hasSlaPolicyId" #before>
          <SLACardLabel :chat="chat" class="ltr:mr-1 rtl:ml-1" />
        </template>
      </CardLabels>
    </div>
  </div>
</template>
