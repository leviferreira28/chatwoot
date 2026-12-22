<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';

// "Editar descrição" of an open HubSoft atendimento (Suporte tab and close dialog): the agent
// rewrites its opening description, which is what the team reads later, typically with the AI
// summary of the whole conversation in sections, and may close it in the same step.
const props = defineProps({
  conversationId: { type: [Number, String], required: true },
  ticketId: { type: [Number, String], required: true },
  description: { type: String, default: '' },
});

const emit = defineEmits(['saved']);

const { t } = useI18n();

const isOpen = ref(false);
const text = ref('');
const closeTicket = ref(false);
const isSummarizing = ref(false);
const isSaving = ref(false);

const start = () => {
  text.value = props.description;
  closeTicket.value = false;
  isOpen.value = true;
};

// HubSoft keeps plain text: the summary's markdown marks go
const plainText = value =>
  value
    .replace(/\*\*/g, '')
    .replace(/^#+\s*/gm, '')
    .trim();

const summarize = async () => {
  isSummarizing.value = true;
  try {
    const { data } = await HubsoftAPI.ticketSummary(props.conversationId);
    const summary = plainText(data.summary || '');
    if (summary) text.value = summary;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT_TICKET_EDITOR.ERROR'));
  } finally {
    isSummarizing.value = false;
  }
};

const save = async () => {
  if (!text.value.trim()) return;
  isSaving.value = true;
  try {
    const { data } = await HubsoftAPI.updateTicket({
      conversationId: props.conversationId,
      ticketId: props.ticketId,
      description: text.value.trim(),
      close: closeTicket.value,
    });
    useAlert(data.message);
    isOpen.value = false;
    emit('saved', { closed: closeTicket.value });
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT_TICKET_EDITOR.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div class="flex flex-col gap-2">
    <div v-if="!isOpen">
      <Button
        type="button"
        :label="$t('HUBSOFT_TICKET_EDITOR.EDIT')"
        icon="i-lucide-pencil"
        link
        xs
        @click="start"
      />
    </div>
    <template v-else>
      <div class="flex items-center justify-between gap-2">
        <span class="text-label-small text-n-slate-11">
          {{ $t('HUBSOFT_TICKET_EDITOR.HINT') }}
        </span>
        <Button
          type="button"
          :label="$t('HUBSOFT_TICKET_EDITOR.SUMMARY')"
          icon="i-lucide-sparkles"
          link
          xs
          :is-loading="isSummarizing"
          @click="summarize"
        />
      </div>
      <textarea v-model="text" rows="6" class="!mb-0" />
      <label class="flex items-center gap-2 text-label-small text-n-slate-11">
        <input v-model="closeTicket" type="checkbox" class="!m-0" />
        {{ $t('HUBSOFT_TICKET_EDITOR.CLOSE') }}
      </label>
      <div class="flex justify-end gap-2">
        <Button
          type="button"
          :label="$t('HUBSOFT_TICKET_EDITOR.CANCEL')"
          slate
          faded
          xs
          @click="isOpen = false"
        />
        <Button
          type="button"
          :label="$t('HUBSOFT_TICKET_EDITOR.SAVE')"
          icon="i-lucide-save"
          xs
          :disabled="!text.trim()"
          :is-loading="isSaving"
          @click="save"
        />
      </div>
    </template>
  </div>
</template>
