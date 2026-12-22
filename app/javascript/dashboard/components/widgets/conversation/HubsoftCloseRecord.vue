<script setup>
import { computed } from 'vue';
import { useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import Button from 'dashboard/components-next/button/Button.vue';
import { useConversationSideTabs } from 'dashboard/composables/useConversationSideTabs';
import { hubsoftTicketDraft } from 'dashboard/composables/useHubsoftTicketDraft';
import { HUBSOFT_SECTIONS } from 'dashboard/helper/hubsoft';

// The HubSoft record in the close dialog, without a second form: the atendimento opened in
// the Suporte tab (or the pending one it kept) shows here; without one, "Abrir chamado" takes
// the agent to Suporte › Novo chamado, prepared with the AI agent's suggestion. Required by the
// account, closing waits for it.
const props = defineProps({
  conversation: { type: Object, required: true },
  required: { type: Boolean, default: false },
});

const emit = defineEmits(['openTicket']);

const { selectTab, activeTab, isPanelOpen } = useConversationSideTabs();
const router = useRouter();
const currentChat = useMapGetter('getSelectedChat');

const record = computed(
  () => props.conversation.additional_attributes?.hubsoft_ticket
);

const openTicket = () => {
  const handoff = props.conversation.additional_attributes?.ai_handoff || {};
  hubsoftTicketDraft.value = {
    conversationId: props.conversation.id,
    ticketTypeId: handoff.ticket_type_id || null,
    description: handoff.summary || '',
  };
  const isSupportOpen =
    isPanelOpen.value && activeTab.value === HUBSOFT_SECTIONS.SUPPORT;
  if (!isSupportOpen) selectTab(HUBSOFT_SECTIONS.SUPPORT);
  // Closed from a card of the list: the conversation opens, so its Suporte tab shows
  if (currentChat.value?.id !== props.conversation.id) {
    router.push(
      frontendURL(
        conversationUrl({
          accountId: props.conversation.account_id,
          id: props.conversation.id,
        })
      )
    );
  }
  emit('openTicket');
};
</script>

<template>
  <div
    class="flex items-start gap-2 p-3 mt-1 rounded-xl outline outline-1"
    :class="
      record || !required ? 'outline-n-weak' : 'outline-n-ruby-6 bg-n-ruby-2'
    "
  >
    <span
      class="size-4 mt-0.5 shrink-0"
      :class="
        record
          ? 'i-lucide-circle-check text-n-teal-11'
          : 'i-lucide-file-plus text-n-slate-11'
      "
    />
    <div class="flex flex-col flex-1 gap-1">
      <span class="text-body-main font-medium text-n-slate-12">
        {{
          record
            ? $t('HUBSOFT_CLOSE_RECORD.DONE', {
                protocol: record.protocol,
                type: record.type || '-',
              })
            : $t('HUBSOFT_CLOSE_RECORD.MISSING')
        }}
      </span>
      <span v-if="!record" class="text-label-small text-n-slate-11">
        {{
          required
            ? $t('HUBSOFT_CLOSE_RECORD.REQUIRED')
            : $t('HUBSOFT_CLOSE_RECORD.OPTIONAL')
        }}
      </span>
    </div>
    <Button
      v-if="!record"
      :label="$t('HUBSOFT_CLOSE_RECORD.OPEN')"
      icon="i-lucide-headset"
      xs
      :slate="!required"
      :faded="!required"
      @click="openTicket"
    />
  </div>
</template>
