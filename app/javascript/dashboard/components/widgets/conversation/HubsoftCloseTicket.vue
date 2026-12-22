<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import TasksAPI from 'dashboard/api/captain/tasks';
import Button from 'dashboard/components-next/button/Button.vue';
import { SELECTED_SERVICE_ATTRIBUTE } from 'dashboard/helper/hubsoft';

// Registering the conversation in HubSoft before closing it, in the close dialog: the type,
// the summary (blank; the AI writes it on a click, from the whole conversation) and the
// agent's observations, then "Registrar no HubSoft", which opens it already closed and shows
// the protocol. Resolving is a separate step; the account may require the record first. A
// conversation already registered (in the Suporte tab, or a ticket of the same type pending
// or opened today, which the server keeps instead of a second one) needs nothing more.
const props = defineProps({
  conversation: { type: Object, required: true },
  required: { type: Boolean, default: false },
});

const { t } = useI18n();

const justRegistered = ref(null);
const isRegistering = ref(false);
const ticketTypeId = ref('');
const description = ref('');
const observations = ref('');
const ticketTypes = ref([]);
const isSummarizing = ref(false);

const record = computed(
  () =>
    props.conversation.additional_attributes?.hubsoft_ticket ||
    justRegistered.value
);
const serviceId = computed(
  () => props.conversation.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE]
);
const canRegister = computed(() =>
  Boolean(serviceId.value && ticketTypeId.value && description.value.trim())
);
// Required by the account: resolving waits for the record
const isComplete = computed(() => !props.required || Boolean(record.value));

const loadTicketTypes = async () => {
  if (ticketTypes.value.length) return;
  try {
    const { data } = await HubsoftAPI.ticketTypes();
    ticketTypes.value = data.payload;
  } catch (error) {
    ticketTypes.value = [];
  }
};

// The AI agent's handover suggests the type; the summary starts blank
watch(
  () => props.conversation.id,
  () => {
    const handoff = props.conversation.additional_attributes?.ai_handoff || {};
    justRegistered.value = null;
    ticketTypeId.value = handoff.ticket_type_id || '';
    description.value = '';
    observations.value = '';
    loadTicketTypes();
  },
  { immediate: true }
);

// HubSoft keeps plain text: the summary's markdown marks go
const plainText = text =>
  text
    .replace(/\*\*/g, '')
    .replace(/^#+\s*/gm, '')
    .trim();

const summarize = async () => {
  isSummarizing.value = true;
  try {
    const { data } = await TasksAPI.summarize(props.conversation.id);
    const summary = plainText(data.message || '');
    if (summary) description.value = summary;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT_CLOSE_TICKET.ERROR'));
  } finally {
    isSummarizing.value = false;
  }
};

// Opens it in HubSoft already closed; the conversation stays open until resolved
const register = async () => {
  if (!canRegister.value) return;
  isRegistering.value = true;
  const notes = observations.value.trim();
  try {
    const { data } = await HubsoftAPI.createTicket({
      serviceId: serviceId.value,
      ticketTypeId: ticketTypeId.value,
      description: [
        description.value.trim(),
        notes && `${t('HUBSOFT_CLOSE_TICKET.OBSERVATIONS')}: ${notes}`,
      ]
        .filter(Boolean)
        .join('\n\n'),
      closed: true,
      skipPending: true,
      conversationId: props.conversation.id,
    });
    const type = ticketTypes.value.find(item => item.id === ticketTypeId.value);
    justRegistered.value = { protocol: data.protocol, type: type?.name };
    useAlert(data.message);
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT_CLOSE_TICKET.ERROR'));
  } finally {
    isRegistering.value = false;
  }
};

defineExpose({ isComplete });
</script>

<template>
  <div
    class="flex flex-col gap-2 p-3 mt-1 rounded-xl outline outline-1 outline-n-weak"
  >
    <div class="flex items-center gap-2">
      <span
        class="size-4"
        :class="
          record
            ? 'i-lucide-circle-check text-n-teal-11'
            : 'i-lucide-file-check text-n-brand'
        "
      />
      <span class="text-body-main font-medium text-n-slate-12">
        {{
          record
            ? $t('HUBSOFT_CLOSE_TICKET.DONE', {
                protocol: record.protocol,
                type: record.type || '-',
              })
            : $t('HUBSOFT_CLOSE_TICKET.TITLE')
        }}
      </span>
      <span
        v-if="!record"
        v-tooltip.top="$t('HUBSOFT_CLOSE_TICKET.HELP')"
        class="i-lucide-circle-help size-3.5 text-n-slate-10"
      />
    </div>
    <template v-if="!record">
      <p v-if="!serviceId" class="mb-0 text-label-small text-n-ruby-11">
        {{ $t('HUBSOFT_CLOSE_TICKET.NO_SERVICE') }}
      </p>
      <template v-else>
        <select v-model="ticketTypeId" class="!mb-0">
          <option value="" disabled>
            {{ $t('HUBSOFT_CLOSE_TICKET.TYPE') }}
          </option>
          <option v-for="type in ticketTypes" :key="type.id" :value="type.id">
            {{ type.name }}
          </option>
        </select>
        <div class="flex items-center justify-between gap-2">
          <span class="text-label-small text-n-slate-11">
            {{ $t('HUBSOFT_CLOSE_TICKET.DESCRIPTION') }}
          </span>
          <Button
            :label="$t('HUBSOFT_CLOSE_TICKET.SUMMARY')"
            icon="i-lucide-sparkles"
            link
            xs
            :is-loading="isSummarizing"
            @click="summarize"
          />
        </div>
        <textarea
          v-model="description"
          rows="4"
          class="!mb-0"
          :placeholder="t('HUBSOFT_CLOSE_TICKET.DESCRIPTION_PLACEHOLDER')"
        />
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('HUBSOFT_CLOSE_TICKET.OBSERVATIONS') }}
          <textarea
            v-model="observations"
            rows="2"
            class="!mb-0"
            :placeholder="t('HUBSOFT_CLOSE_TICKET.OBSERVATIONS_PLACEHOLDER')"
          />
        </label>
        <div class="flex items-center justify-between gap-2">
          <span class="text-label-small text-n-slate-11">
            {{
              required
                ? $t('HUBSOFT_CLOSE_TICKET.REQUIRED')
                : $t('HUBSOFT_CLOSE_TICKET.OPTIONAL')
            }}
          </span>
          <Button
            :label="$t('HUBSOFT_CLOSE_TICKET.REGISTER')"
            icon="i-lucide-file-check"
            sm
            :disabled="!canRegister"
            :is-loading="isRegistering"
            @click="register"
          />
        </div>
      </template>
    </template>
  </div>
</template>
