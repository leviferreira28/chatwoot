<script setup>
import { computed } from 'vue';
import { useAccount } from 'dashboard/composables/useAccount';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import {
  FOLLOWUP_MINUTES,
  autoResolveCutsFollowup,
  followupTotal,
} from './followupChoice';

// "Retomar conversa parada": when the customer stops answering the agent, it picks the
// conversation up again twice and then closes it, only within the hours chosen here
const followup = defineModel({ type: Object, required: true });

const { currentAccount } = useAccount();

const STEPS = ['primeira_min', 'segunda_min', 'encerrar_min'];
const HOURS = Array.from({ length: 25 }, (_, hour) => hour);

const autoResolveAfter = computed(
  () => currentAccount.value?.settings?.auto_resolve_after
);
const cutByAutoResolve = computed(() =>
  autoResolveCutsFollowup(followup.value, autoResolveAfter.value)
);

const update = (key, value) => {
  followup.value = { ...followup.value, [key]: value };
};
</script>

<template>
  <div class="flex flex-col gap-4">
    <label class="flex items-start gap-3 cursor-pointer">
      <Switch
        :model-value="followup.ativo"
        @update:model-value="value => update('ativo', value)"
      />
      <span class="flex flex-col gap-1">
        <span
          class="flex items-center gap-1 text-body-main text-n-slate-12 font-medium"
        >
          {{ $t('AI_AGENTS.FOLLOWUP.TITLE') }}
          <HelpTip
            :title="$t('AI_AGENTS.FOLLOWUP.TITLE')"
            :text="$t('AI_AGENTS.FOLLOWUP.HELP')"
          />
        </span>
        <span class="text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FOLLOWUP.DESCRIPTION') }}
        </span>
      </span>
    </label>

    <template v-if="followup.ativo">
      <div class="grid gap-3 sm:grid-cols-3">
        <label
          v-for="step in STEPS"
          :key="step"
          class="flex flex-col gap-1 text-label-small text-n-slate-11"
        >
          {{ $t(`AI_AGENTS.FOLLOWUP.STEPS.${step}`) }}
          <input
            type="number"
            class="!mb-0"
            :min="FOLLOWUP_MINUTES.min"
            :max="FOLLOWUP_MINUTES.max"
            :value="followup[step]"
            @input="update(step, Number($event.target.value))"
          />
        </label>
      </div>

      <div class="flex flex-wrap items-end gap-3">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FOLLOWUP.FROM') }}
          <select
            class="!mb-0"
            :value="followup.inicio"
            @change="update('inicio', Number($event.target.value))"
          >
            <option
              v-for="hour in HOURS.slice(0, 24)"
              :key="hour"
              :value="hour"
            >
              {{ $t('AI_AGENTS.FOLLOWUP.HOUR', { hour }) }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('AI_AGENTS.FOLLOWUP.TO') }}
          <select
            class="!mb-0"
            :value="followup.fim"
            @change="update('fim', Number($event.target.value))"
          >
            <option v-for="hour in HOURS.slice(1)" :key="hour" :value="hour">
              {{ $t('AI_AGENTS.FOLLOWUP.HOUR', { hour }) }}
            </option>
          </select>
        </label>
      </div>

      <p class="mb-0 text-label-small text-n-slate-11">
        {{
          $t('AI_AGENTS.FOLLOWUP.SUMMARY', {
            first: followup.primeira_min,
            second: followup.primeira_min + followup.segunda_min,
            total: followupTotal(followup),
          })
        }}
      </p>
      <p
        v-if="followup.inicio >= followup.fim"
        class="mb-0 text-label-small text-n-ruby-11"
      >
        {{ $t('AI_AGENTS.FOLLOWUP.BAD_HOURS') }}
      </p>
      <p
        v-if="cutByAutoResolve"
        class="mb-0 px-3 py-2 rounded-lg bg-n-amber-3 text-label-small text-n-amber-11"
      >
        {{
          $t('AI_AGENTS.FOLLOWUP.AUTO_RESOLVE_WARNING', {
            minutes: autoResolveAfter,
            total: followupTotal(followup),
          })
        }}
      </p>
    </template>
  </div>
</template>
