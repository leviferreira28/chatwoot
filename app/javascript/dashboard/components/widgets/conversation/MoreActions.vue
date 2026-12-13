<script setup>
import { computed, onUnmounted, ref } from 'vue';
import { useToggle } from '@vueuse/core';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import EmailTranscriptModal from './EmailTranscriptModal.vue';
import ResolveAction from '../../buttons/ResolveAction.vue';
import ButtonV4 from 'dashboard/components-next/button/Button.vue';
import DropdownMenu from 'dashboard/components-next/dropdown-menu/DropdownMenu.vue';
import ConversationToolsHost from './tools/ConversationToolsHost.vue';
import ConversationFolderPicker from 'dashboard/routes/dashboard/conversation/folders/ConversationFolderPicker.vue';
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './tools/events';
import { useConversationQueueActions } from 'dashboard/composables/useConversationQueueActions';
import { useGuidedTour } from 'dashboard/composables/useGuidedTour';
import { useCustomerLoyalty } from 'dashboard/composables/useCustomerLoyalty';

import { conversationCallback } from 'dashboard/helper/conversationCallback';
import { openCommandBar } from 'dashboard/modules/command-bar/openCommandBar';
import { SNOOZE_CONVERSATION_PAGE } from 'dashboard/modules/command-bar/commands';
import {
  CMD_MUTE_CONVERSATION,
  CMD_SEND_TRANSCRIPT,
  CMD_UNMUTE_CONVERSATION,
} from 'dashboard/helper/commandbar/events';

// No props needed as we're getting currentChat from the store directly
const store = useStore();
const { t } = useI18n();

const [showEmailActionsModal, toggleEmailModal] = useToggle(false);
const [showActionsDropdown, toggleDropdown] = useToggle(false);
const folderPickerRef = ref(null);

const currentChat = computed(() => store.getters.getSelectedChat);
const currentUserId = computed(() => store.getters.getCurrentUserID);
const { startTour } = useGuidedTour();
const { canMark, isMarked, toggleLoyalty } = useCustomerLoyalty(currentChat);

const assignToMe = async () => {
  try {
    await store.dispatch('assignAgent', {
      conversationId: currentChat.value.id,
      agentId: currentUserId.value,
    });
    useAlert(t('CONVERSATION_TOOLS.MENU.ASSIGNED_TO_ME'));
  } catch (error) {
    useAlert(t('CONVERSATION_TOOLS.MENU.ASSIGN_ERROR'));
  }
};
const { returnToQueue, handToBot, canHandToBot } =
  useConversationQueueActions();

// WhatsApp (official) and API inboxes, where the QR code WhatsApp inboxes live
const INTERACTIVE_CHANNELS = ['Channel::Whatsapp', 'Channel::Api'];
const currentInbox = computed(() =>
  store.getters['inboxes/getInbox'](currentChat.value.inbox_id)
);

// The ⋮ menu, in the order of use: take it, hand it on (queue, bot), plan ahead
// (schedule, hold), bring help in, then the other tools and finally the guided tour
const toolMenuItems = computed(() => {
  const isOpen = currentChat.value.status !== 'resolved';
  const assigneeId = currentChat.value.meta?.assignee?.id;
  const item = (icon, label, action) => ({
    icon,
    label,
    action,
    value: action,
  });
  const items = [];
  if (isOpen && assigneeId !== currentUserId.value) {
    items.push(
      item(
        'i-lucide-user-check',
        t('CONVERSATION_TOOLS.MENU.ASSIGN_TO_ME'),
        'assign_to_me'
      )
    );
  }
  if (isOpen && assigneeId) {
    items.push(
      item(
        'i-lucide-undo-2',
        t('CONVERSATION_TOOLS.MENU.RETURN_TO_QUEUE'),
        'return_to_queue'
      )
    );
  }
  if (canHandToBot.value && isOpen && currentChat.value.status !== 'pending') {
    items.push(
      item('i-lucide-bot', t('CONVERSATION_TOOLS.MENU.TO_BOT'), 'to_bot')
    );
  }
  if (isOpen) {
    items.push(
      item(
        'i-lucide-calendar-clock',
        t('CONVERSATION_TOOLS.MENU.SCHEDULE'),
        CONVERSATION_TOOLS.SCHEDULE
      )
    );
  }
  if (currentChat.value.status === 'open' && assigneeId) {
    items.push(
      item(
        'i-lucide-circle-pause',
        t('CONVERSATION_TOOLS.MENU.HOLD'),
        CONVERSATION_TOOLS.HOLD
      )
    );
  }
  // Snooze (Chatwoot): leaves the open list until the chosen time or the customer's reply
  if (currentChat.value.status === 'open') {
    items.push(
      item(
        'i-lucide-alarm-clock-minus',
        t('CONVERSATION_TOOLS.MENU.SNOOZE'),
        'snooze'
      )
    );
  }
  items.push(
    item('i-lucide-folder-heart', t('KZ_FOLDERS.ADD_TO'), 'kz_folders')
  );
  if (canMark.value) {
    items.push(
      item(
        isMarked.value ? 'i-lucide-user-x' : 'i-lucide-heart-handshake',
        isMarked.value
          ? t('CONVERSATION_QUEUE.LOYALTY.UNMARK')
          : t('CONVERSATION_QUEUE.LOYALTY.MARK'),
        'loyalty'
      )
    );
  }
  if (!conversationCallback(currentChat.value)) {
    items.push(
      item(
        'i-lucide-bell-ring',
        t('CONVERSATION_TOOLS.MENU.CALLBACK'),
        CONVERSATION_TOOLS.CALLBACK
      )
    );
  }
  items.push(
    item(
      'i-lucide-user-plus',
      t('CONVERSATION_TOOLS.MENU.COLLEAGUES'),
      CONVERSATION_TOOLS.COLLEAGUES
    )
  );
  if (INTERACTIVE_CHANNELS.includes(currentInbox.value?.channel_type)) {
    items.push(
      item(
        'i-lucide-list-checks',
        t('CONVERSATION_TOOLS.MENU.INTERACTIVE'),
        CONVERSATION_TOOLS.INTERACTIVE
      )
    );
  }
  items.push(
    item(
      'i-lucide-arrow-right-left',
      t('CONVERSATION_TOOLS.MENU.INBOX_TRANSFER'),
      CONVERSATION_TOOLS.INBOX_TRANSFER
    ),
    item(
      'i-lucide-forward',
      t('CONVERSATION_TOOLS.MENU.FORWARD'),
      CONVERSATION_TOOLS.FORWARD
    ),
    item(
      'i-lucide-star',
      t('CONVERSATION_TOOLS.MENU.STARRED'),
      CONVERSATION_TOOLS.STARRED
    ),
    item(
      'i-lucide-scroll-text',
      t('CONVERSATION_TOOLS.MENU.AI_LOG'),
      CONVERSATION_TOOLS.AI_LOG
    )
  );
  return items;
});

const TOOL_ACTIONS = Object.values(CONVERSATION_TOOLS);
const autoTranslate = computed(() => store.getters.getAutoTranslate);

const actionMenuItems = computed(() => {
  const items = [];

  if (!currentChat.value.muted) {
    items.push({
      icon: 'i-lucide-volume-off',
      label: t('CONTACT_PANEL.MUTE_CONTACT'),
      action: 'mute',
      value: 'mute',
    });
  } else {
    items.push({
      icon: 'i-lucide-volume-1',
      label: t('CONTACT_PANEL.UNMUTE_CONTACT'),
      action: 'unmute',
      value: 'unmute',
    });
  }

  items.push({
    icon: 'i-lucide-share',
    label: t('CONTACT_PANEL.SEND_TRANSCRIPT'),
    action: 'send_transcript',
    value: 'send_transcript',
  });

  const { enabled, disabledInConversation, language } = autoTranslate.value;
  if (enabled) {
    items.push({
      icon: 'i-lucide-languages',
      label: disabledInConversation
        ? t('CONVERSATION.HEADER.AUTO_TRANSLATE.TURN_ON')
        : t('CONVERSATION.HEADER.AUTO_TRANSLATE.TURN_OFF'),
      hint: disabledInConversation ? '' : language,
      action: 'auto_translate',
      value: 'auto_translate',
    });
  }

  return [
    ...toolMenuItems.value,
    ...items,
    {
      icon: 'i-lucide-circle-help',
      label: t('CONVERSATION_TOOLS.MENU.HELP'),
      action: 'help',
      value: 'help',
    },
  ];
});

const toggleAutoTranslate = async () => {
  const disabled = !autoTranslate.value.disabledInConversation;
  try {
    await store.dispatch('setConversationAutoTranslate', {
      conversationId: currentChat.value.id,
      disabled,
    });
    useAlert(
      disabled
        ? t('CONVERSATION.HEADER.AUTO_TRANSLATE.TURNED_OFF')
        : t('CONVERSATION.HEADER.AUTO_TRANSLATE.TURNED_ON')
    );
  } catch {
    useAlert(t('CONVERSATION.HEADER.AUTO_TRANSLATE.UPDATE_FAILED'));
  }
};

const handleActionClick = ({ action }) => {
  toggleDropdown(false);

  if (action === 'mute') {
    store.dispatch('muteConversation', currentChat.value.id);
    useAlert(t('CONTACT_PANEL.MUTED_SUCCESS'));
  } else if (action === 'unmute') {
    store.dispatch('unmuteConversation', currentChat.value.id);
    useAlert(t('CONTACT_PANEL.UNMUTED_SUCCESS'));
  } else if (action === 'send_transcript') {
    toggleEmailModal();
  } else if (action === 'auto_translate') {
    toggleAutoTranslate();
  } else if (action === 'kz_folders') {
    folderPickerRef.value.open(currentChat.value.id);
  } else if (action === 'snooze') {
    openCommandBar({ page: SNOOZE_CONVERSATION_PAGE });
  } else if (action === 'return_to_queue') {
    returnToQueue(currentChat.value);
  } else if (action === 'loyalty') {
    toggleLoyalty();
  } else if (action === 'to_bot') {
    handToBot(currentChat.value);
  } else if (action === 'assign_to_me') {
    assignToMe();
  } else if (action === 'help') {
    startTour();
  } else if (TOOL_ACTIONS.includes(action)) {
    emitter.emit(CONVERSATION_TOOL_EVENT, { tool: action });
  }
};

// These functions are needed for the event listeners
const mute = () => {
  store.dispatch('muteConversation', currentChat.value.id);
  useAlert(t('CONTACT_PANEL.MUTED_SUCCESS'));
};

const unmute = () => {
  store.dispatch('unmuteConversation', currentChat.value.id);
  useAlert(t('CONTACT_PANEL.UNMUTED_SUCCESS'));
};

emitter.on(CMD_MUTE_CONVERSATION, mute);
emitter.on(CMD_UNMUTE_CONVERSATION, unmute);

const openEmailModal = () => toggleEmailModal(true);
emitter.on(CMD_SEND_TRANSCRIPT, openEmailModal);

onUnmounted(() => {
  emitter.off(CMD_MUTE_CONVERSATION, mute);
  emitter.off(CMD_UNMUTE_CONVERSATION, unmute);
  emitter.off(CMD_SEND_TRANSCRIPT, openEmailModal);
});
</script>

<template>
  <div class="relative flex items-center gap-2 actions--container">
    <ResolveAction
      data-tour="resolve"
      :conversation-id="currentChat.id"
      :status="currentChat.status"
    />
    <div
      v-on-clickaway="() => toggleDropdown(false)"
      class="relative flex items-center group"
    >
      <ButtonV4
        v-tooltip="$t('CONVERSATION.HEADER.MORE_ACTIONS')"
        size="sm"
        variant="ghost"
        color="slate"
        icon="i-lucide-more-vertical"
        class="rounded-md group-hover:bg-n-alpha-2"
        @click="toggleDropdown()"
      />
      <DropdownMenu
        v-if="showActionsDropdown"
        :menu-items="actionMenuItems"
        class="mt-1 ltr:right-0 rtl:left-0 top-full"
        @action="handleActionClick"
      >
        <template #trailing-icon="{ item }">
          <span
            v-if="item.hint"
            class="flex-shrink-0 ms-auto ps-4 text-sm text-n-slate-11"
          >
            {{ item.hint }}
          </span>
        </template>
      </DropdownMenu>
    </div>
    <ConversationToolsHost />
    <ConversationFolderPicker ref="folderPickerRef" />
    <EmailTranscriptModal
      v-if="showEmailActionsModal"
      :show="showEmailActionsModal"
      :current-chat="currentChat"
      @cancel="toggleEmailModal"
    />
  </div>
</template>
