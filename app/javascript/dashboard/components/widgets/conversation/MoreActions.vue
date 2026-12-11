<script setup>
import { computed, onUnmounted } from 'vue';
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
import { CONVERSATION_TOOL_EVENT, CONVERSATION_TOOLS } from './tools/events';
import { useAdmin } from 'dashboard/composables/useAdmin';
import ConversationToolsAPI from 'dashboard/api/conversationTools';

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

const currentChat = computed(() => store.getters.getSelectedChat);
const { isAdmin } = useAdmin();

// WhatsApp (official) and API inboxes, where the QR code WhatsApp inboxes live
const INTERACTIVE_CHANNELS = ['Channel::Whatsapp', 'Channel::Api'];
const currentInbox = computed(() =>
  store.getters['inboxes/getInbox'](currentChat.value.inbox_id)
);

const toolMenuItems = computed(() => {
  const isOpen = currentChat.value.status !== 'resolved';
  const items = [];
  if (isOpen && currentChat.value.meta?.assignee) {
    items.push({
      icon: 'i-lucide-undo-2',
      label: t('CONVERSATION_TOOLS.MENU.RETURN_TO_QUEUE'),
      action: 'return_to_queue',
      value: 'return_to_queue',
    });
  }
  if (isOpen && currentChat.value.status !== 'pending') {
    items.push({
      icon: 'i-lucide-bot',
      label: t('CONVERSATION_TOOLS.MENU.TO_BOT'),
      action: 'to_bot',
      value: 'to_bot',
    });
  }
  items.push(
    {
      icon: 'i-lucide-arrow-left-right',
      label: t('CONVERSATION_TOOLS.MENU.INBOX_TRANSFER'),
      action: CONVERSATION_TOOLS.INBOX_TRANSFER,
      value: CONVERSATION_TOOLS.INBOX_TRANSFER,
    },
    {
      icon: 'i-lucide-clock',
      label: t('CONVERSATION_TOOLS.MENU.SCHEDULE'),
      action: CONVERSATION_TOOLS.SCHEDULE,
      value: CONVERSATION_TOOLS.SCHEDULE,
    }
  );
  if (INTERACTIVE_CHANNELS.includes(currentInbox.value?.channel_type)) {
    items.push({
      icon: 'i-lucide-list-checks',
      label: t('CONVERSATION_TOOLS.MENU.INTERACTIVE'),
      action: CONVERSATION_TOOLS.INTERACTIVE,
      value: CONVERSATION_TOOLS.INTERACTIVE,
    });
  }
  items.push(
    {
      icon: 'i-lucide-forward',
      label: t('CONVERSATION_TOOLS.MENU.FORWARD'),
      action: CONVERSATION_TOOLS.FORWARD,
      value: CONVERSATION_TOOLS.FORWARD,
    },
    {
      icon: 'i-lucide-star',
      label: t('CONVERSATION_TOOLS.MENU.STARRED'),
      action: CONVERSATION_TOOLS.STARRED,
      value: CONVERSATION_TOOLS.STARRED,
    },
    {
      icon: 'i-lucide-scroll-text',
      label: t('CONVERSATION_TOOLS.MENU.AI_LOG'),
      action: CONVERSATION_TOOLS.AI_LOG,
      value: CONVERSATION_TOOLS.AI_LOG,
    }
  );
  if (isOpen && isAdmin.value) {
    items.push({
      icon: 'i-lucide-circle-x',
      label: t('CONVERSATION.CLOSE_DIALOG.BUTTON'),
      action: CONVERSATION_TOOLS.CLOSE,
      value: CONVERSATION_TOOLS.CLOSE,
    });
  }
  return items;
});

// Back to the queue of the team the conversation first came to
const returnToQueue = async () => {
  try {
    await ConversationToolsAPI.returnToQueue(currentChat.value.id);
    useAlert(t('CONVERSATION_TOOLS.MENU.RETURNED_TO_QUEUE'));
  } catch (error) {
    useAlert(t('CONVERSATION_TOOLS.MENU.RETURN_TO_QUEUE_ERROR'));
  }
};

// The bot (n8n/AI) answers the pending conversations, like the Automação tab
const handToBot = async () => {
  if (currentChat.value.meta?.assignee) {
    await store.dispatch('assignAgent', {
      conversationId: currentChat.value.id,
      agentId: null,
    });
  }
  await store.dispatch('toggleStatus', {
    conversationId: currentChat.value.id,
    status: 'pending',
  });
  useAlert(t('CONVERSATION_TOOLS.MENU.HANDED_TO_BOT'));
};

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

  return [...items, ...toolMenuItems.value];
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
  } else if (action === 'return_to_queue') {
    returnToQueue();
  } else if (action === 'to_bot') {
    handToBot();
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
    <EmailTranscriptModal
      v-if="showEmailActionsModal"
      :show="showEmailActionsModal"
      :current-chat="currentChat"
      @cancel="toggleEmailModal"
    />
  </div>
</template>
