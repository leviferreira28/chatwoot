<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import HubsoftAPI from 'dashboard/api/hubsoft';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { useAlert } from 'dashboard/composables';
import { SELECTED_SERVICE_ATTRIBUTE } from 'dashboard/helper/hubsoft';

// The "Registrar no HubSoft" part of closing a conversation: the atendimento opens already
// closed on the conversation's service, with a type and a summary (both suggested by the AI
// agent's handover when there was one). A pending atendimento of the same type is kept and
// no new one opens. Required by the account, it can't be switched off.
const props = defineProps({
  conversation: { type: Object, default: null },
  required: { type: Boolean, default: false },
});

const { t } = useI18n();

const enabled = ref(true);
const ticketTypeId = ref('');
const description = ref('');
const ticketTypes = ref([]);
const isSummarizing = ref(false);

// A new description by the AI, from the whole conversation: the AI agent's part and the
// agent's, so the record covers everything
const summarize = async () => {
  isSummarizing.value = true;
  try {
    const { data } = await HubsoftAPI.ticketSummary(props.conversation.id);
    description.value = data.summary;
  } catch (error) {
    useAlert(
      error?.response?.data?.error || t('HUBSOFT_CLOSE_TICKET.SUMMARY_ERROR')
    );
  } finally {
    isSummarizing.value = false;
  }
};

const serviceId = computed(
  () => props.conversation?.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE]
);
const isRegistering = computed(() => props.required || enabled.value);
const isComplete = computed(
  () =>
    !isRegistering.value ||
    Boolean(serviceId.value && ticketTypeId.value && description.value.trim())
);

const reset = async () => {
  const handoff = props.conversation?.additional_attributes?.ai_handoff || {};
  enabled.value = true;
  ticketTypeId.value = handoff.ticket_type_id || '';
  description.value = handoff.summary || '';
  if (ticketTypes.value.length) return;
  try {
    const { data } = await HubsoftAPI.ticketTypes();
    ticketTypes.value = data.payload;
  } catch (error) {
    ticketTypes.value = [];
  }
};

watch(() => props.conversation?.id, reset, { immediate: true });

// Registers before the conversation closes; returns the message for the agent, or throws
const register = async () => {
  if (!isRegistering.value) return null;
  const { data } = await HubsoftAPI.createTicket({
    serviceId: serviceId.value,
    ticketTypeId: ticketTypeId.value,
    description: description.value.trim(),
    closed: true,
    skipPending: true,
    conversationId: props.conversation.id,
  });
  return data.message;
};

defineExpose({ isComplete, register });
</script>

<template>
  <div
    class="flex flex-col gap-2 p-3 mt-1 rounded-xl outline outline-1 outline-n-weak"
  >
    <label
      class="flex items-center gap-2 text-body-main font-medium text-n-slate-12"
    >
      <Switch v-if="!required" v-model="enabled" />
      <span v-else class="i-lucide-file-check size-4 text-n-brand" />
      {{ $t('HUBSOFT_CLOSE_TICKET.TITLE') }}
      <span
        v-tooltip.top="$t('HUBSOFT_CLOSE_TICKET.HELP')"
        class="i-lucide-circle-help size-3.5 text-n-slate-10"
      />
    </label>
    <template v-if="isRegistering">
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
        <textarea
          v-model="description"
          rows="4"
          class="!mb-0"
          :placeholder="t('HUBSOFT_CLOSE_TICKET.DESCRIPTION')"
        />
        <Button
          v-tooltip.top="$t('HUBSOFT_CLOSE_TICKET.SUMMARY_HELP')"
          :label="$t('HUBSOFT_CLOSE_TICKET.SUMMARY')"
          icon="i-lucide-sparkles"
          slate
          faded
          xs
          class="self-start"
          :is-loading="isSummarizing"
          @click="summarize"
        />
      </template>
    </template>
  </div>
</template>
