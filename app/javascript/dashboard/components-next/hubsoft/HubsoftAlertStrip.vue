<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { emitter } from 'shared/helpers/mitt';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import { useHubsoftAlert } from 'dashboard/composables/useHubsoftAlert';
import {
  useConversationSideTabs,
  isHubsoftEnabled,
} from 'dashboard/composables/useConversationSideTabs';
import {
  HUBSOFT_SECTIONS,
  debtSummary,
  formatCurrency,
} from 'dashboard/helper/hubsoft';
import ConversationFolderPicker from 'dashboard/routes/dashboard/conversation/folders/ConversationFolderPicker.vue';

// Strip at the top of the conversation when the customer has an alert in HubSoft, so the
// agent sees it without opening the HubSoft panel
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const { load, alertsFor, suspendedFor, loadInvoices, invoicesOf } =
  useHubsoftAlert();
const { selectTab, activeTab, isPanelOpen } = useConversationSideTabs();
const conversationRef = computed(() => props.conversation);
const alerts = alertsFor(conversationRef);
const hidden = ref(new Set());
const isExpanded = ref(false);
const folderPickerRef = ref(null);

// A suspended service shows here too, with what is overdue
const suspended = suspendedFor(conversationRef);
watch(suspended, service => service && loadInvoices(service.id), {
  immediate: true,
});
const suspensionText = computed(() => {
  if (!suspended.value) return '';
  const summary = debtSummary(invoicesOf(suspended.value.id));
  return summary.overdueCount
    ? t('HUBSOFT.SUSPENSION.STRIP_WITH_DEBT', {
        status: suspended.value.status,
        total: formatCurrency(summary.overdueTotal),
        days: summary.daysOverdue,
      })
    : suspended.value.status;
});

const visible = computed(
  () =>
    (alerts.value.length > 0 || Boolean(suspended.value)) &&
    !hidden.value.has(props.conversation.id)
);
const text = computed(() => alerts.value.map(alert => alert.text).join('\n'));

watch(
  [() => props.conversation.id, isHubsoftEnabled],
  ([id, enabled]) => {
    isExpanded.value = false;
    if (id && enabled) load(id);
  },
  { immediate: true }
);

const sendToCustomer = () => {
  emitter.emit(BUS_EVENTS.INSERT_INTO_RICH_EDITOR, text.value);
};
const openSection = section => {
  if (isPanelOpen.value && activeTab.value === section) return;
  selectTab(section);
};
const openSupport = () => openSection(HUBSOFT_SECTIONS.SUPPORT);
// The payment promise sits on the Financeiro tab
const openFinance = () => openSection(HUBSOFT_SECTIONS.FINANCE);
const hide = () => {
  hidden.value = new Set([...hidden.value, props.conversation.id]);
};
</script>

<template>
  <div
    v-if="visible"
    role="alert"
    class="flex items-start gap-2 px-3 py-2 bg-n-ruby-3 text-n-ruby-12 border-b border-n-ruby-6"
  >
    <span
      class="i-lucide-triangle-alert size-5 mt-0.5 flex-shrink-0 text-n-ruby-11"
    />
    <button
      type="button"
      class="flex flex-col flex-1 min-w-0 text-start"
      @click="isExpanded = !isExpanded"
    >
      <span
        v-if="suspended"
        class="flex items-center gap-1 text-label-small font-semibold"
      >
        <span class="i-lucide-octagon-pause size-3.5" />
        {{ suspensionText }}
      </span>
      <template v-if="alerts.length">
        <span class="text-label-small font-semibold">
          {{ $t('HUBSOFT.ALERTS.STRIP_TITLE') }}
        </span>
        <span
          class="text-body-main whitespace-pre-line break-words"
          :class="{ 'line-clamp-2': !isExpanded }"
        >
          {{ text }}
        </span>
      </template>
    </button>
    <div class="flex items-center gap-1 flex-shrink-0">
      <button
        v-if="alerts.length"
        type="button"
        class="flex items-center gap-1 h-7 px-2 rounded-md bg-n-ruby-9 text-white hover:bg-n-ruby-10 text-label-small"
        @click="sendToCustomer"
      >
        <span class="i-lucide-send size-3.5" />
        {{ $t('HUBSOFT.ALERTS.SEND') }}
      </button>
      <button
        type="button"
        class="flex items-center gap-1 h-7 px-2 rounded-md hover:bg-n-ruby-4 text-label-small"
        @click="folderPickerRef.open(conversation.id)"
      >
        <span class="i-lucide-folder-plus size-3.5" />
        {{ $t('HUBSOFT.ALERTS.FOLDER') }}
      </button>
      <button
        v-if="suspended"
        type="button"
        class="flex items-center gap-1 h-7 px-2 rounded-md bg-n-ruby-9 text-white hover:bg-n-ruby-10 text-label-small"
        @click="openFinance"
      >
        <span class="i-lucide-handshake size-3.5" />
        {{ $t('HUBSOFT.SUSPENSION.PROMISE') }}
      </button>
      <button
        type="button"
        class="h-7 px-2 rounded-md hover:bg-n-ruby-4 text-label-small"
        @click="openSupport"
      >
        {{ $t('HUBSOFT.ALERTS.OPEN') }}
      </button>
      <button
        type="button"
        class="grid place-content-center size-7 rounded-md hover:bg-n-ruby-4"
        :aria-label="$t('HUBSOFT.ALERTS.HIDE')"
        @click="hide"
      >
        <span class="i-lucide-x size-4" />
      </button>
    </div>
    <ConversationFolderPicker ref="folderPickerRef" />
  </div>
</template>
