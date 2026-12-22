<script setup>
import { ref, watch } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// One reason of service: what the agent reads (name, when to use it, what to do) and what
// KzChat applies (team, label and the HubSoft atendimento and service order types)
const props = defineProps({
  reason: { type: Object, required: true },
  teams: { type: Array, required: true },
  labels: { type: Array, required: true },
  ticketTypes: { type: Array, required: true },
  orderTypes: { type: Array, required: true },
  isSaving: { type: Boolean, default: false },
});

const emit = defineEmits(['save', 'cancel']);

const form = ref({});

// The conversation's priority (as in Chatwoot) when an AI agent hands it to the team
const PRIORITIES = ['urgent', 'high', 'medium', 'low'];

watch(
  () => props.reason,
  reason => {
    form.value = {
      name: reason.name || '',
      description: reason.description || '',
      instructions: reason.instructions || '',
      team_id: reason.team_id || '',
      priority: reason.priority || '',
      label_title: reason.label_title || '',
      hubsoft_ticket_type_id: reason.hubsoft_ticket_type_id || '',
      hubsoft_order_type_id: reason.hubsoft_order_type_id || '',
      disables_order: reason.disables_order || false,
      auto_close: reason.auto_close || false,
      active: reason.active !== false,
    };
  },
  { immediate: true }
);

const submit = () => {
  emit('save', {
    ...form.value,
    team_id: form.value.team_id || null,
    priority: form.value.priority || null,
    label_title: form.value.label_title || null,
    hubsoft_ticket_type_id: form.value.hubsoft_ticket_type_id || null,
    hubsoft_order_type_id: form.value.hubsoft_order_type_id || null,
  });
};
</script>

<template>
  <form
    class="flex flex-col gap-4 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
    @submit.prevent="submit"
  >
    <div class="grid gap-3 sm:grid-cols-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SERVICE_REASONS.FORM.NAME') }}
        <input
          v-model.trim="form.name"
          class="!mb-0 font-mono"
          :placeholder="$t('SERVICE_REASONS.FORM.NAME_PLACEHOLDER')"
        />
        <span>{{ $t('SERVICE_REASONS.FORM.NAME_HINT') }}</span>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SERVICE_REASONS.FORM.TEAM') }}
        <select v-model="form.team_id" class="!mb-0">
          <option value="">{{ $t('SERVICE_REASONS.FORM.NO_TEAM') }}</option>
          <option v-for="team in teams" :key="team.id" :value="team.id">
            {{ team.name }}
          </option>
        </select>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        <span class="flex items-center gap-1">
          {{ $t('SERVICE_REASONS.FORM.PRIORITY') }}
          <span
            v-tooltip.top="$t('SERVICE_REASONS.FORM.PRIORITY_HELP')"
            class="i-lucide-circle-help size-3.5 text-n-slate-10"
          />
        </span>
        <select v-model="form.priority" class="!mb-0">
          <option value="">
            {{ $t('CONVERSATION.PRIORITY.OPTIONS.NONE') }}
          </option>
          <option v-for="level in PRIORITIES" :key="level" :value="level">
            {{ $t(`CONVERSATION.PRIORITY.OPTIONS.${level.toUpperCase()}`) }}
          </option>
        </select>
      </label>
    </div>

    <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
      {{ $t('SERVICE_REASONS.FORM.DESCRIPTION') }}
      <input v-model.trim="form.description" class="!mb-0" />
      <span>{{ $t('SERVICE_REASONS.FORM.DESCRIPTION_HINT') }}</span>
    </label>

    <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
      {{ $t('SERVICE_REASONS.FORM.INSTRUCTIONS') }}
      <textarea v-model.trim="form.instructions" rows="3" class="!mb-0" />
      <span>{{ $t('SERVICE_REASONS.FORM.INSTRUCTIONS_HINT') }}</span>
    </label>

    <div class="grid gap-3 sm:grid-cols-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SERVICE_REASONS.FORM.LABEL') }}
        <input
          v-model.trim="form.label_title"
          list="service-reason-labels"
          class="!mb-0"
        />
        <datalist id="service-reason-labels">
          <option
            v-for="label in labels"
            :key="label.id"
            :value="label.title"
          />
        </datalist>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SERVICE_REASONS.FORM.TICKET_TYPE') }}
        <select
          v-if="ticketTypes.length"
          v-model="form.hubsoft_ticket_type_id"
          class="!mb-0"
        >
          <option value="">{{ $t('SERVICE_REASONS.FORM.NONE') }}</option>
          <option v-for="type in ticketTypes" :key="type.id" :value="type.id">
            {{ type.name }} ({{ type.id }})
          </option>
        </select>
        <input
          v-else
          v-model.number="form.hubsoft_ticket_type_id"
          type="number"
          min="1"
          class="!mb-0"
        />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SERVICE_REASONS.FORM.ORDER_TYPE') }}
        <select
          v-if="orderTypes.length"
          v-model="form.hubsoft_order_type_id"
          class="!mb-0"
        >
          <option value="">{{ $t('SERVICE_REASONS.FORM.NONE') }}</option>
          <option v-for="type in orderTypes" :key="type.id" :value="type.id">
            {{ type.name }} ({{ type.id }})
          </option>
        </select>
        <input
          v-else
          v-model.number="form.hubsoft_order_type_id"
          type="number"
          min="1"
          class="!mb-0"
        />
      </label>
    </div>

    <div class="flex flex-wrap gap-6">
      <label class="flex items-center gap-2 text-body-main text-n-slate-12">
        <Switch v-model="form.auto_close" />
        {{ $t('SERVICE_REASONS.FORM.AUTO_CLOSE') }}
      </label>
      <label class="flex items-center gap-2 text-body-main text-n-slate-12">
        <Switch v-model="form.disables_order" />
        {{ $t('SERVICE_REASONS.FORM.DISABLES_ORDER') }}
      </label>
      <label class="flex items-center gap-2 text-body-main text-n-slate-12">
        <Switch v-model="form.active" />
        {{ $t('SERVICE_REASONS.FORM.ACTIVE') }}
      </label>
    </div>

    <div class="flex gap-2">
      <Button
        type="submit"
        :label="$t('SERVICE_REASONS.FORM.SAVE')"
        :is-loading="isSaving"
      />
      <Button
        type="button"
        variant="faded"
        color="slate"
        :label="$t('SERVICE_REASONS.FORM.CANCEL')"
        @click="emit('cancel')"
      />
    </div>
  </form>
</template>
