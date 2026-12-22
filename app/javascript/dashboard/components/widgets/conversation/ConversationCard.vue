<script setup>
import { computed, ref, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import { getLastMessage } from 'dashboard/helper/conversationHelper';
import Avatar from 'next/avatar/Avatar.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import MessagePreview from './MessagePreview.vue';
import TimeAgo from 'dashboard/components/ui/TimeAgo.vue';
import CardLabels from './conversationCardComponents/CardLabels.vue';
import CardPriorityIcon from 'dashboard/components-next/Conversation/ConversationCard/CardPriorityIcon.vue';
import SLACardLabel from './components/SLACardLabel.vue';
import VoiceCallStatus from './VoiceCallStatus.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import ChannelIcon from 'dashboard/components-next/icon/ChannelIcon.vue';
import { useConversationMarks } from 'dashboard/composables/useConversationMarks';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { conversationHold } from 'dashboard/helper/conversationHold';
import { isAwaitingAccept } from 'dashboard/helper/conversationQueue';
import {
  conversationCallback,
  isCallbackLate,
} from 'dashboard/helper/conversationCallback';
import AdReferralBadge from './tools/AdReferralBadge.vue';
import { openQuickRead } from 'dashboard/composables/useQuickRead';

const props = defineProps({
  chat: { type: Object, required: true },
  currentContact: { type: Object, required: true },
  assignee: { type: Object, default: () => ({}) },
  inbox: { type: Object, default: () => ({}) },
  selected: { type: Boolean, default: false },
  isActiveChat: { type: Boolean, default: false },
  showAssignee: { type: Boolean, default: false },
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

const MAX_UNREAD_SHOWN = 99;
const photoOpen = ref(false);
const selectedIds = useMapGetter('bulkActions/getSelectedConversationIds');
// Once a card is checked every card shows its checkbox, as in ZPRO
const selectionActive = computed(() => selectedIds.value.length > 0);
const { isPinned, isStarred, toggleStar } = useConversationMarks();
const { isAdmin } = useAdmin();
const showCloseButton = computed(
  () => props.canClose && isAdmin.value && props.chat.status !== 'resolved'
);

const pinned = computed(() => isPinned(props.chat.id));
const hold = computed(() => conversationHold(props.chat));
const awaitingAccept = computed(() => isAwaitingAccept(props.chat));
const loyaltyMark = computed(
  () => props.chat.additional_attributes?.loyalty_mark || null
);
const callback = computed(() => conversationCallback(props.chat));
const starred = computed(() => isStarred(props.chat.id));
const teamName = computed(() => props.chat.meta?.team?.name);
const currentUser = useMapGetter('getCurrentUser');
// The current agent joined this conversation as a guest, by accepting an invitation
const isInvitedGuest = computed(() =>
  (props.chat.additional_attributes?.invited_agent_ids || []).includes(
    currentUser.value?.id
  )
);

const unreadCount = computed(() => props.chat.unread_count);
const hasUnread = computed(() => unreadCount.value > 0);
const unreadLabel = computed(() =>
  unreadCount.value > MAX_UNREAD_SHOWN
    ? `${MAX_UNREAD_SHOWN}+`
    : String(unreadCount.value)
);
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

const isAIAssignee = computed(() =>
  ['AgentBot', 'Captain::Assistant'].includes(props.chat?.meta?.assignee_type)
);

const hasSlaPolicyId = computed(
  () => props.chat?.applied_sla?.id && !props.currentContact?.blocked
);

const showLabelsSection = computed(() => {
  return props.chat.labels?.length > 0 || hasSlaPolicyId.value;
});

const messagePreviewClass = computed(() =>
  hasUnread.value ? 'font-medium text-n-slate-12' : 'text-n-slate-11'
);

const showChips = computed(
  () =>
    teamName.value ||
    (props.showAssignee && props.assignee.name) ||
    props.chat.priority
);

// The photo opens enlarged; without a photo the click opens the conversation as usual
const onAvatarClick = event => {
  if (!props.currentContact.thumbnail) return;
  event.stopPropagation();
  photoOpen.value = true;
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
    photoOpen.value = false;
  }
);
</script>

<template>
  <div
    class="relative flex items-start gap-2 px-3 py-2.5 cursor-pointer conversation border-b border-n-slate-3 hover:bg-n-alpha-1 dark:hover:bg-n-alpha-3 group"
    :class="{
      'active animate-card-select bg-n-brand/10 shadow-[inset_0.1875rem_0_0_0] shadow-n-brand':
        isActiveChat,
      'selected bg-n-slate-2': selected,
    }"
    data-tour="conversation-card"
    @click="$emit('click', $event)"
    @contextmenu="$emit('contextmenu', $event)"
  >
    <label
      class="items-center self-center flex-shrink-0 cursor-pointer"
      :class="selectionActive || selected ? 'flex' : 'hidden group-hover:flex'"
      @click.stop
    >
      <Checkbox v-model="selectedModel" />
    </label>
    <button
      type="button"
      class="relative flex-shrink-0 mt-0.5"
      :class="currentContact.thumbnail ? 'cursor-zoom-in' : ''"
      :title="currentContact.thumbnail ? $t('CHAT_LIST.OPEN_PHOTO') : ''"
      @click="onAvatarClick"
    >
      <Avatar
        :name="currentContact.name"
        :src="currentContact.thumbnail"
        :size="40"
        :status="currentContact.availability_status"
        hide-offline-status
      />
      <span
        v-if="hasUnread"
        class="absolute -top-1 -end-1 z-[5] grid place-content-center min-w-[1.125rem] h-[1.125rem] px-1 rounded-full bg-n-ruby-9 text-white text-xxs font-semibold tabular-nums ring-2 ring-n-solid-1"
      >
        {{ unreadLabel }}
      </span>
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
        class="absolute -bottom-1 -start-1 z-[5] grid place-content-center size-[1.125rem] rounded-full bg-n-iris-9 text-white ring-1 ring-n-solid-1"
      >
        <span class="i-lucide-shuffle size-2.5" />
      </span>
    </button>
    <div class="flex flex-col flex-1 min-w-0 gap-0.5">
      <div class="flex items-center min-w-0 gap-1.5">
        <h4
          class="conversation--user text-sm my-0 capitalize truncate min-w-0 text-n-slate-12"
          :class="hasUnread ? 'font-semibold' : 'font-medium'"
        >
          {{ currentContact.name }}
        </h4>
        <span class="flex-shrink-0 text-xxs text-n-slate-10 tabular-nums">
          {{ `#${chat.id}` }}
        </span>
        <span
          class="flex items-center flex-shrink-0 gap-0.5 ms-auto leading-4 text-xxs"
        >
          <span class="hidden items-center gap-0.5 group-hover:flex">
            <button
              type="button"
              class="flex items-center !p-0.5 !m-0 !min-h-0 !h-auto rounded text-n-slate-10 hover:text-n-slate-12 hover:bg-n-alpha-3 hover:shadow-sm transition-colors"
              :title="$t('QUICK_READ.ACTION')"
              @click.stop="
                openQuickRead({ id: chat.id, title: currentContact.name })
              "
            >
              <Icon icon="i-lucide-eye" class="size-3.5" />
            </button>
            <button
              type="button"
              class="flex items-center !p-0.5 !m-0 !min-h-0 !h-auto rounded text-n-slate-10 hover:text-n-slate-12 hover:bg-n-alpha-3 hover:shadow-sm transition-colors"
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
              class="flex items-center !p-0.5 !m-0 !min-h-0 !h-auto rounded text-n-slate-10 hover:text-n-slate-12 hover:bg-n-alpha-3 hover:shadow-sm transition-colors"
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
              class="flex items-center !p-0.5 !m-0 !min-h-0 !h-auto rounded text-n-ruby-9 hover:text-n-ruby-11 hover:bg-n-ruby-9/10 hover:shadow-sm transition-colors"
              :title="$t('CONVERSATION.CLOSE_DIALOG.BUTTON')"
              @click.stop="emit('closeConversation')"
            >
              <Icon icon="i-lucide-circle-x" class="size-3.5" />
            </button>
          </span>
          <AdReferralBadge :conversation="chat" icon-only />
          <span
            v-if="callback"
            class="flex items-center"
            :class="
              isCallbackLate(callback) ? 'text-n-ruby-11' : 'text-n-amber-11'
            "
            :title="$t('CONVERSATION_CALLBACK.CARD', { note: callback.note })"
          >
            <Icon icon="i-lucide-calendar-clock" class="size-3.5" />
          </span>
          <span
            v-if="loyaltyMark"
            class="flex items-center text-n-teal-11"
            :title="
              $t('CONVERSATION_QUEUE.LOYALTY.CARD', {
                agent: loyaltyMark.agent_name,
              })
            "
          >
            <Icon icon="i-lucide-heart-handshake" class="size-3.5" />
          </span>
          <span
            v-if="awaitingAccept"
            class="flex items-center text-n-blue-11"
            :title="$t('CONVERSATION_QUEUE.CARD_AWAITING_ACCEPT')"
          >
            <Icon icon="i-lucide-hourglass" class="size-3.5" />
          </span>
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
            class="flex items-center !p-0.5 !m-0 !min-h-0 !h-auto rounded hover:bg-n-alpha-3 hover:shadow-sm transition-colors"
            :class="starred ? '' : 'hidden group-hover:flex'"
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
      </div>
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
        class="my-0 leading-5 h-5 min-w-0 text-sm"
        :class="messagePreviewClass"
      />
      <p
        v-else
        key="no-messages"
        class="my-0 leading-5 h-5 min-w-0 text-sm truncate text-n-slate-11"
      >
        {{ $t('CHAT_LIST.NO_MESSAGES') }}
      </p>
      <div v-if="showChips" class="flex items-center min-w-0 gap-1 mt-0.5">
        <span
          v-if="teamName"
          :title="teamName"
          class="inline-flex items-center min-w-0 gap-0.5 px-1.5 py-px rounded-md bg-n-teal-3 text-n-teal-11 text-xxs font-medium"
        >
          <Icon icon="i-lucide-users" class="size-3 flex-shrink-0" />
          <span class="truncate">{{ teamName }}</span>
        </span>
        <span
          v-if="isInvitedGuest"
          v-tooltip.top="$t('COLLEAGUE_INVITATIONS.GUEST_HINT')"
          class="inline-flex items-center flex-shrink-0 gap-0.5 px-1.5 py-px rounded-md bg-n-iris-3 text-n-iris-11 text-xxs font-medium"
        >
          <Icon icon="i-lucide-user-plus" class="size-3 flex-shrink-0" />
          {{ $t('COLLEAGUE_INVITATIONS.GUEST') }}
        </span>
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
      <CardLabels
        v-if="showLabelsSection"
        :conversation-labels="chat.labels"
        class="mt-0.5 mb-0"
      >
        <template v-if="hasSlaPolicyId" #before>
          <SLACardLabel :chat="chat" class="ltr:mr-1 rtl:ml-1" />
        </template>
      </CardLabels>
    </div>
    <Teleport v-if="photoOpen" to="body">
      <div
        class="fixed inset-0 z-[100] flex flex-col items-center justify-center gap-3 bg-black/70 cursor-zoom-out"
        @click.stop="photoOpen = false"
      >
        <img
          :src="currentContact.thumbnail"
          :alt="currentContact.name"
          class="max-h-[80vh] max-w-[90vw] rounded-xl shadow-lg"
        />
        <span class="text-sm font-medium text-white">
          {{ currentContact.name }}
        </span>
      </div>
    </Teleport>
  </div>
</template>
