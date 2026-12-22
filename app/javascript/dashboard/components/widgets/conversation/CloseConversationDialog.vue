<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAdmin } from 'dashboard/composables/useAdmin';
import ConversationApi from 'dashboard/api/inbox/conversation';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Icon from 'dashboard/components-next/icon/Icon.vue';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import { useAccount } from 'dashboard/composables/useAccount';
import {
  greetingPeriod,
  renderStandardMessage,
} from 'dashboard/helper/standardMessages';
import { conversationProtocol } from 'dashboard/helper/conversationTimer';
import { allowedCloseModes } from 'dashboard/helper/closeModes';
import {
  isHubsoftEnabled,
  loadHubsoftStatus,
} from 'dashboard/composables/useConversationSideTabs';
import HubsoftCloseTicket from './HubsoftCloseTicket.vue';

// Closes a conversation from the list: the usual way (with the satisfaction survey
// when the inbox has it), with a farewell message, or directly. Agents see the ways the
// administrator allowed them (Configurações > Fluxo de conversas). With HubSoft, the
// conversation is registered there in the same step, already closed (offered, or required by
// the account), unless it already was.
const { t } = useI18n();
const store = useStore();
const { isAdmin } = useAdmin();
// The account record with its settings; the login's account list has no settings
const { currentAccount } = useAccount();
const currentUser = useMapGetter('getCurrentUser');

// The account's closing message (Mensagens padrão), or the built-in one
const farewellText = chat =>
  renderStandardMessage(
    currentAccount.value?.settings?.closing_message ||
      t('CONVERSATION.CLOSE_DIALOG.FAREWELL_DEFAULT'),
    {
      greeting: t(
        `STANDARD_MESSAGES.GREETINGS.${greetingPeriod(new Date().getHours())}`
      ),
      contactName: chat?.meta?.sender?.name,
      protocol: conversationProtocol(chat),
      agentName: currentUser.value?.display_name || currentUser.value?.name,
    }
  );

const dialogRef = ref(null);
const conversation = ref(null);
const mode = ref('default');
const farewellMessage = ref('');
const isSaving = ref(false);

// The conversation as the store has it now: a HubSoft record made in the Suporte tab arrives
// live
const liveConversation = computed(
  () =>
    store.getters.getConversationById(conversation.value?.id) ||
    conversation.value
);
const ticketRef = ref(null);

const isTicketRequired = computed(
  () => currentAccount.value?.settings?.hubsoft_ticket_required === true
);

const MODE_OPTIONS = {
  default: {
    icon: 'i-lucide-check-check',
    title: 'CONVERSATION.CLOSE_DIALOG.DEFAULT',
    hint: 'CONVERSATION.CLOSE_DIALOG.DEFAULT_HINT',
  },
  farewell: {
    icon: 'i-lucide-hand',
    title: 'CONVERSATION.CLOSE_DIALOG.FAREWELL',
    hint: 'CONVERSATION.CLOSE_DIALOG.FAREWELL_HINT',
  },
  direct: {
    icon: 'i-lucide-circle-x',
    title: 'CONVERSATION.CLOSE_DIALOG.DIRECT',
    hint: 'CONVERSATION.CLOSE_DIALOG.DIRECT_HINT',
  },
};

const options = computed(() =>
  allowedCloseModes(currentAccount.value?.settings, isAdmin.value).map(key => ({
    key,
    icon: MODE_OPTIONS[key].icon,
    title: t(MODE_OPTIONS[key].title),
    hint: t(MODE_OPTIONS[key].hint),
  }))
);

const isReady = computed(
  () =>
    (mode.value !== 'farewell' || farewellMessage.value.trim().length > 0) &&
    !(isHubsoftEnabled.value && ticketRef.value?.isComplete === false)
);

const open = chat => {
  conversation.value = chat;
  mode.value = options.value[0].key;
  farewellMessage.value = farewellText(chat);
  loadHubsoftStatus();
  dialogRef.value.open();
};

// Registered in HubSoft first: a failure keeps the conversation open, with the reason
const registerTicket = async () => {
  try {
    const message = await ticketRef.value?.register();
    if (message) useAlert(message);
    return true;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT_CLOSE_TICKET.ERROR'));
    return false;
  }
};

const close = async () => {
  if (!isReady.value) return;
  isSaving.value = true;
  if (isHubsoftEnabled.value && !(await registerTicket())) {
    isSaving.value = false;
    return;
  }
  try {
    await ConversationApi.toggleStatus({
      conversationId: conversation.value.id,
      status: 'resolved',
      closeMode: mode.value,
      farewellMessage:
        mode.value === 'farewell' ? farewellMessage.value : undefined,
    });
    useAlert(t('CONVERSATION.CLOSE_DIALOG.DONE'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(t('CONVERSATION.CLOSE_DIALOG.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="
      $t('CONVERSATION.CLOSE_DIALOG.TITLE', {
        id: conversation?.id,
        name: conversation?.meta?.sender?.name || '',
      })
    "
    :confirm-button-label="$t('CONVERSATION.CLOSE_DIALOG.CONFIRM')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="md"
    @confirm="close"
  >
    <div class="flex flex-col gap-2">
      <button
        v-for="option in options"
        :key="option.key"
        type="button"
        class="flex items-start gap-3 p-3 text-start rounded-xl outline outline-1 transition-colors"
        :class="
          mode === option.key
            ? 'outline-n-brand bg-n-brand/10'
            : 'outline-n-weak hover:bg-n-alpha-1'
        "
        @click="mode = option.key"
      >
        <Icon
          :icon="option.icon"
          class="size-5 mt-0.5 flex-shrink-0"
          :class="mode === option.key ? 'text-n-brand' : 'text-n-slate-11'"
        />
        <span class="flex flex-col">
          <span class="text-body-main font-medium text-n-slate-12">
            {{ option.title }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ option.hint }}
          </span>
        </span>
      </button>
      <textarea
        v-if="mode === 'farewell'"
        v-model="farewellMessage"
        rows="3"
        class="!mb-0 mt-1"
      />
      <HubsoftCloseTicket
        v-if="isHubsoftEnabled && conversation"
        ref="ticketRef"
        :conversation="liveConversation"
        :required="isTicketRequired"
      />
    </div>
  </Dialog>
</template>
