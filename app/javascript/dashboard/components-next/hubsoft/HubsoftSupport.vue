<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import { HUBSOFT_RESULT_ALERT } from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import HubsoftTicketEditor from './HubsoftTicketEditor.vue';
import CustomerRecurrence from 'dashboard/components-next/Conversation/recurrence/CustomerRecurrence.vue';

// Support for the service: its connection at a glance, a CPE restart, a form that opens
// a HubSoft atendimento (with an optional service order), the service's tickets still open
// and its ticket history.
const props = defineProps({
  service: {
    type: Object,
    required: true,
  },
  conversationId: {
    type: [Number, String],
    required: true,
  },
  customerPhones: {
    type: Array,
    default: () => [],
  },
  hasManyServices: {
    type: Boolean,
    default: false,
  },
});

const TABS = { NEW: 'new', OPEN: 'open', HISTORY: 'history' };

const { t } = useI18n();

const activeTab = ref(TABS.NEW);
const ticketTypes = ref([]);
const ticketTypeId = ref(null);
const description = ref('');
const openOrder = ref(false);
// Only a record of the contact: opened already closed, never with a service order
const closed = ref(false);
const isCreating = ref(false);
const tickets = ref([]);
const isLoadingTickets = ref(false);
const isSummarizing = ref(false);

const openTickets = ref([]);
// Each tab with its label; Abertos also shows how many there are
const tabs = computed(() => [
  { key: TABS.NEW, label: t('HUBSOFT.NEW_TICKET') },
  {
    key: TABS.OPEN,
    label: openTickets.value.length
      ? t('HUBSOFT.OPEN_TICKETS_COUNT', { count: openTickets.value.length })
      : t('HUBSOFT.OPEN_TICKETS'),
  },
  { key: TABS.HISTORY, label: t('HUBSOFT.TICKET_HISTORY') },
]);
// 5 at a time, with "Mostrar mais"; a ticket opens to show its opening and closing descriptions
const TICKETS_PAGE = 5;
const shownCount = ref(TICKETS_PAGE);
const expandedTicketId = ref(null);
const tabTickets = computed(() =>
  activeTab.value === TABS.OPEN ? openTickets.value : tickets.value
);
const visibleTickets = computed(() =>
  tabTickets.value.slice(0, shownCount.value)
);
const hiddenCount = computed(
  () => tabTickets.value.length - visibleTickets.value.length
);
const showMore = () => {
  shownCount.value += TICKETS_PAGE;
};
const toggleTicket = id => {
  expandedTicketId.value = expandedTicketId.value === id ? null : id;
};
watch(activeTab, () => {
  shownCount.value = TICKETS_PAGE;
  expandedTicketId.value = null;
});

// HubSoft keeps the description as plain text: drop the summary's markdown marks
const plainText = text =>
  text
    .replace(/\*\*/g, '')
    .replace(/^#+\s*/gm, '')
    .trim();

// The AI summary of the whole conversation, in sections (customer, AI, agent, solution),
// fills the ticket description for the agent to review
const summarizeIntoDescription = async () => {
  isSummarizing.value = true;
  try {
    const response = await HubsoftAPI.ticketSummary(props.conversationId);
    const summary = plainText(response.data.summary || '');
    if (summary) description.value = summary;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT.SUMMARY_ERROR'));
  } finally {
    isSummarizing.value = false;
  }
};

const loadTicketTypes = async () => {
  if (ticketTypes.value.length) return;
  try {
    const response = await HubsoftAPI.ticketTypes();
    ticketTypes.value = response.data.payload;
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.LOAD_ERROR')
    );
  }
};

// The history lists every ticket; Abertos only those HubSoft keeps pending by their status
const loadTickets = async () => {
  isLoadingTickets.value = true;
  try {
    const [all, open] = await Promise.all([
      HubsoftAPI.tickets(props.service.id),
      HubsoftAPI.tickets(props.service.id, { open: true }),
    ]);
    tickets.value = all.data.payload;
    openTickets.value = open.data.payload;
  } catch (error) {
    tickets.value = [];
    openTickets.value = [];
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.LOAD_ERROR')
    );
  } finally {
    isLoadingTickets.value = false;
  }
};

const createTicket = async () => {
  if (!description.value.trim()) return;
  isCreating.value = true;
  try {
    const response = await HubsoftAPI.createTicket({
      serviceId: props.service.id,
      ticketTypeId: ticketTypeId.value,
      description: description.value.trim(),
      openOrder: closed.value ? false : openOrder.value,
      closed: closed.value,
      // A pending atendimento of the same type is kept, with a note, instead of an error
      skipPending: true,
      conversationId: props.conversationId,
    });
    useAlert(response.data.message, HUBSOFT_RESULT_ALERT);
    description.value = '';
    openOrder.value = false;
    closed.value = false;
    activeTab.value = TABS.OPEN;
    loadTickets();
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('HUBSOFT.TICKET_ERROR'),
      HUBSOFT_RESULT_ALERT
    );
  } finally {
    isCreating.value = false;
  }
};

watch(
  () => props.service.id,
  () => {
    activeTab.value = TABS.NEW;
    tickets.value = [];
    openTickets.value = [];
    loadTicketTypes();
    // Loaded up front so the Abertos tab shows how many there are
    loadTickets();
  },
  { immediate: true }
);

watch(activeTab, tab => {
  if (tab !== TABS.NEW) loadTickets();
});
</script>

<template>
  <div class="flex flex-col gap-3">
    <CustomerRecurrence
      :conversation-id="conversationId"
      :phones="customerPhones"
      :service-id="service.id"
      :has-many-services="hasManyServices"
    />
    <div class="flex items-center gap-2 text-label-small">
      <span
        class="size-2 rounded-full shrink-0"
        :class="
          service.connected === true
            ? 'bg-n-teal-9'
            : service.connected === false
              ? 'bg-n-ruby-9'
              : 'bg-n-slate-8'
        "
      />
      <span class="flex-1 min-w-0 text-n-slate-12 truncate">
        {{ service.connection_text || $t('HUBSOFT.NO_CONNECTION_DATA') }}
      </span>
      <HelpTip
        :title="$t('HELP_TIP.SUPPORT.TITLE')"
        :text="$t('HELP_TIP.SUPPORT.TEXT')"
      />
    </div>

    <div class="flex flex-col gap-2 pt-3 border-t border-n-weak">
      <span class="text-label text-n-slate-12">
        {{ $t('HUBSOFT.TICKETS') }}
      </span>
      <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
        <button
          v-for="tab in tabs"
          :key="tab.key"
          type="button"
          class="flex-1 py-1 rounded-md text-label-small"
          :class="
            activeTab === tab.key
              ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="activeTab = tab.key"
        >
          {{ tab.label }}
        </button>
      </div>

      <form
        v-if="activeTab === TABS.NEW"
        class="flex flex-col gap-2"
        @submit.prevent="createTicket"
      >
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('HUBSOFT.TICKET_TYPE') }}
          <select v-model="ticketTypeId" class="!mb-0 !py-1 text-label-small">
            <option :value="null">
              {{ $t('HUBSOFT.TICKET_TYPE_DEFAULT') }}
            </option>
            <option v-for="type in ticketTypes" :key="type.id" :value="type.id">
              {{ type.name }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          <span class="flex items-center justify-between gap-2">
            {{ $t('HUBSOFT.TICKET_DESCRIPTION') }}
            <Button
              type="button"
              :label="$t('HUBSOFT.SUMMARIZE_CONVERSATION')"
              icon="i-lucide-sparkles"
              :is-loading="isSummarizing"
              ghost
              xs
              @click="summarizeIntoDescription"
            />
          </span>
          <textarea
            v-model="description"
            rows="3"
            class="!mb-0 text-label-small"
            :placeholder="$t('HUBSOFT.TICKET_DESCRIPTION_PLACEHOLDER')"
          />
        </label>
        <label class="flex items-center gap-2 text-label-small text-n-slate-12">
          <input v-model="closed" type="checkbox" class="!m-0" />
          {{ $t('HUBSOFT.OPEN_CLOSED') }}
        </label>
        <label
          v-if="!closed"
          class="flex items-center gap-2 text-label-small text-n-slate-12"
        >
          <input v-model="openOrder" type="checkbox" class="!m-0" />
          {{ $t('HUBSOFT.OPEN_ORDER') }}
        </label>
        <Button
          type="submit"
          :label="
            closed
              ? $t('HUBSOFT.CREATE_CLOSED_TICKET')
              : $t('HUBSOFT.CREATE_TICKET')
          "
          icon="i-lucide-ticket-plus"
          :is-loading="isCreating"
          :disabled="!description.trim()"
          sm
        />
      </form>

      <template v-else>
        <p
          v-if="!isLoadingTickets && !visibleTickets.length"
          class="text-label-small text-n-slate-11"
        >
          {{
            activeTab === TABS.OPEN
              ? $t('HUBSOFT.NO_OPEN_TICKETS')
              : $t('HUBSOFT.NO_TICKETS')
          }}
        </p>
        <div
          v-for="ticket in visibleTickets"
          :key="ticket.id"
          class="flex flex-col gap-1 p-2.5 rounded-lg border border-n-weak bg-n-alpha-1 text-label-small"
        >
          <div class="flex items-center justify-between gap-2">
            <span class="text-n-slate-12 tabular-nums">
              {{ ticket.protocol }}
            </span>
            <span class="px-1.5 rounded bg-n-alpha-2 text-n-slate-11">
              {{ ticket.status }}
            </span>
          </div>
          <span class="text-n-slate-12">{{ ticket.type }}</span>
          <span class="text-n-slate-11">
            {{
              $t('HUBSOFT.TICKET_OPENED', {
                date: ticket.opened_on,
                user: ticket.responsible || '',
              })
            }}
          </span>
          <template v-if="expandedTicketId === ticket.id">
            <span class="mt-1 font-medium text-n-slate-12">
              {{ $t('HUBSOFT.TICKET_OPENING') }}
            </span>
            <span class="text-n-slate-11 whitespace-pre-line break-words">
              {{ ticket.description || '-' }}
            </span>
            <template v-if="ticket.closing_description">
              <span class="mt-1 font-medium text-n-slate-12">
                {{ $t('HUBSOFT.TICKET_CLOSING') }}
              </span>
              <span class="text-n-slate-11 whitespace-pre-line break-words">
                {{ ticket.closing_description }}
              </span>
            </template>
          </template>
          <span
            v-else-if="ticket.description"
            class="text-n-slate-11 line-clamp-2"
          >
            {{ ticket.description }}
          </span>
          <button
            v-if="ticket.description || ticket.closing_description"
            type="button"
            class="self-start text-n-brand hover:underline"
            @click="toggleTicket(ticket.id)"
          >
            {{
              expandedTicketId === ticket.id
                ? $t('HUBSOFT.TICKET_HIDE_DETAILS')
                : $t('HUBSOFT.TICKET_SHOW_DETAILS')
            }}
          </button>
          <span
            v-for="order in ticket.orders"
            :key="order.number"
            class="text-n-slate-11"
          >
            {{ $t('HUBSOFT.SERVICE_ORDER', order) }}
          </span>
          <HubsoftTicketEditor
            v-if="activeTab === TABS.OPEN && conversationId"
            :conversation-id="conversationId"
            :ticket-id="ticket.id"
            :description="ticket.description || ''"
            @saved="loadTickets"
          />
        </div>
        <button
          v-if="hiddenCount > 0"
          type="button"
          class="py-1.5 rounded-lg outline outline-1 outline-n-weak text-label-small text-n-slate-11 hover:text-n-slate-12"
          @click="showMore"
        >
          {{ $t('HUBSOFT.TICKETS_SHOW_MORE', { count: hiddenCount }) }}
        </button>
      </template>
    </div>
  </div>
</template>
