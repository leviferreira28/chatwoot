<script setup>
import { computed } from 'vue';

// IA × humano: how many conversations the n8n AI agents solved alone, handed to a human,
// or that only humans handled, overall and per bot (each AI answers with its own bot token)
const props = defineProps({
  aiHuman: { type: Object, required: true },
});

const TOTAL_CARDS = [
  {
    key: 'ai_only',
    icon: 'i-lucide-bot',
    color: 'text-n-iris-11 bg-n-iris-9/10',
  },
  {
    key: 'ai_to_human',
    icon: 'i-lucide-arrow-right-left',
    color: 'text-n-amber-11 bg-n-amber-9/10',
  },
  {
    key: 'human_only',
    icon: 'i-lucide-user-round',
    color: 'text-n-teal-11 bg-n-teal-9/10',
  },
];

const handled = computed(
  () =>
    props.aiHuman.totals.ai_only +
    props.aiHuman.totals.ai_to_human +
    props.aiHuman.totals.human_only
);

const share = value =>
  handled.value ? `${Math.round((value / handled.value) * 100)}%` : '—';
</script>

<template>
  <div
    class="flex flex-col gap-4 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak overflow-x-auto"
  >
    <div>
      <h3 class="text-heading-3 text-n-slate-12">
        {{ $t('PAINEL.AI_HUMAN.TITLE') }}
      </h3>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('PAINEL.AI_HUMAN.DESCRIPTION') }}
      </p>
    </div>
    <div class="grid grid-cols-1 sm:grid-cols-3 gap-3">
      <div
        v-for="card in TOTAL_CARDS"
        :key="card.key"
        class="flex items-center gap-3 p-3 rounded-lg outline outline-1 outline-n-weak"
      >
        <span
          class="grid place-content-center size-9 rounded-lg"
          :class="card.color"
        >
          <span :class="card.icon" class="size-4" />
        </span>
        <div class="flex flex-col">
          <span class="text-label-small text-n-slate-11">
            {{ $t(`PAINEL.AI_HUMAN.${card.key.toUpperCase()}`) }}
          </span>
          <span class="text-heading-2 text-n-slate-12 tabular-nums">
            {{ aiHuman.totals[card.key] }}
            <span class="text-label-small text-n-slate-10">
              {{ share(aiHuman.totals[card.key]) }}
            </span>
          </span>
        </div>
      </div>
    </div>
    <p class="mb-0 text-label-small text-n-slate-11">
      {{
        $t('PAINEL.AI_HUMAN.RESOLVED_BY_AI', {
          count: aiHuman.totals.ai_only_resolved,
        })
      }}
    </p>
    <table v-if="aiHuman.bots.length" class="w-full text-sm min-w-[40rem]">
      <thead>
        <tr class="text-label-small text-n-slate-11">
          <th class="py-2 text-start">{{ $t('PAINEL.AI_HUMAN.BOT') }}</th>
          <th class="py-2 text-end">
            {{ $t('PAINEL.AI_HUMAN.CONVERSATIONS') }}
          </th>
          <th class="py-2 text-end">{{ $t('PAINEL.AI_HUMAN.AI_ONLY') }}</th>
          <th class="py-2 text-end">
            {{ $t('PAINEL.AI_HUMAN.AI_ONLY_RESOLVED') }}
          </th>
          <th class="py-2 text-end">{{ $t('PAINEL.AI_HUMAN.AI_TO_HUMAN') }}</th>
          <th class="py-2 text-end">{{ $t('PAINEL.AI_HUMAN.MESSAGES') }}</th>
        </tr>
      </thead>
      <tbody>
        <tr
          v-for="bot in aiHuman.bots"
          :key="bot.id"
          class="border-t border-n-weak text-n-slate-12"
        >
          <td class="py-2">
            <span class="flex items-center gap-2">
              <span class="i-lucide-bot size-4 text-n-iris-11" />
              {{ bot.name || $t('PAINEL.AI_HUMAN.REMOVED_BOT') }}
            </span>
          </td>
          <td class="py-2 text-end tabular-nums">{{ bot.conversations }}</td>
          <td class="py-2 text-end tabular-nums">{{ bot.ai_only }}</td>
          <td class="py-2 text-end tabular-nums">{{ bot.ai_only_resolved }}</td>
          <td class="py-2 text-end tabular-nums">{{ bot.ai_to_human }}</td>
          <td class="py-2 text-end tabular-nums">{{ bot.messages }}</td>
        </tr>
      </tbody>
    </table>
    <p v-else class="mb-0 text-label-small text-n-slate-11">
      {{ $t('PAINEL.AI_HUMAN.NO_BOTS') }}
    </p>
  </div>
</template>
