<script setup>
import { LONG_WAIT_MINUTES, formatMinutes } from 'dashboard/helper/liveMonitor';
import Button from 'dashboard/components-next/button/Button.vue';

// One card per team queue: who waits and for how long, who of the team is online, the
// queue's hours and distribution, and a button to hand the queue out now.
defineProps({
  queues: {
    type: Array,
    required: true,
  },
  busyAction: {
    type: String,
    default: '',
  },
});

const emit = defineEmits(['distribute', 'viewConversations']);
</script>

<template>
  <div class="flex-1 min-h-0 overflow-y-auto p-4">
    <p
      v-if="!queues.length"
      class="m-auto p-6 text-body-main text-n-slate-11 text-center"
    >
      {{ $t('SUPERVISION.QUEUES.EMPTY') }}
    </p>
    <div
      v-else
      class="grid content-start gap-3 grid-cols-1 md:grid-cols-2 2xl:grid-cols-3"
    >
      <article
        v-for="queue in queues"
        :key="queue.id"
        class="flex flex-col gap-3 p-4 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1"
        :class="
          queue.waiting && !queue.onlineMembers && !queue.closed
            ? 'outline-n-ruby-9'
            : 'outline-n-weak'
        "
      >
        <header class="flex items-start justify-between gap-2">
          <h3 class="text-heading-3 text-n-slate-12 truncate">
            {{ queue.name }}
          </h3>
          <span
            class="flex-shrink-0 px-1.5 py-0.5 rounded text-label-small"
            :class="
              queue.closed
                ? 'bg-n-alpha-2 text-n-slate-11'
                : 'bg-n-teal-9/10 text-n-teal-11'
            "
          >
            <template v-if="!queue.own_hours">
              {{ $t('SUPERVISION.QUEUES.INBOX_HOURS') }}
            </template>
            <template v-else-if="queue.closed">
              {{ $t('SUPERVISION.QUEUES.CLOSED_NOW') }}
            </template>
            <template v-else>
              {{ $t('SUPERVISION.QUEUES.OPEN_NOW') }}
            </template>
          </span>
        </header>

        <dl class="grid grid-cols-3 gap-2 mb-0">
          <div class="flex flex-col">
            <dt class="text-label-small text-n-slate-11">
              {{ $t('SUPERVISION.QUEUES.WAITING') }}
            </dt>
            <dd
              class="text-heading-2 tabular-nums"
              :class="queue.waiting ? 'text-n-amber-11' : 'text-n-slate-12'"
            >
              {{ queue.waiting }}
            </dd>
          </div>
          <div class="flex flex-col">
            <dt class="text-label-small text-n-slate-11">
              {{ $t('SUPERVISION.QUEUES.LONGEST_WAIT') }}
            </dt>
            <dd
              class="text-heading-2 tabular-nums"
              :class="
                queue.longestWait >= LONG_WAIT_MINUTES
                  ? 'text-n-ruby-11'
                  : 'text-n-slate-12'
              "
            >
              {{
                queue.oldest_waiting_since
                  ? formatMinutes(queue.longestWait)
                  : '—'
              }}
            </dd>
          </div>
          <div class="flex flex-col">
            <dt class="text-label-small text-n-slate-11">
              {{ $t('SUPERVISION.QUEUES.ONLINE') }}
            </dt>
            <dd
              class="text-heading-2 tabular-nums"
              :class="
                queue.onlineMembers ? 'text-n-slate-12' : 'text-n-ruby-11'
              "
            >
              {{
                $t('SUPERVISION.QUEUES.ONLINE_COUNT', {
                  online: queue.onlineMembers,
                  total: queue.members,
                })
              }}
            </dd>
          </div>
        </dl>

        <p class="mb-0 text-label-small text-n-slate-11">
          {{
            queue.auto_assign
              ? $t('SUPERVISION.QUEUES.AUTO_ON')
              : $t('SUPERVISION.QUEUES.AUTO_OFF')
          }}
        </p>

        <div class="flex flex-wrap gap-2">
          <Button
            v-tooltip.top="
              queue.closed ? $t('SUPERVISION.QUEUES.DISTRIBUTE_CLOSED') : null
            "
            :label="$t('SUPERVISION.QUEUES.DISTRIBUTE')"
            :disabled="!queue.waiting || queue.closed"
            :is-loading="busyAction === `distribute-${queue.id}`"
            icon="i-lucide-shuffle"
            xs
            @click="emit('distribute', queue)"
          />
          <Button
            :label="$t('SUPERVISION.QUEUES.VIEW')"
            icon="i-lucide-list"
            slate
            faded
            xs
            @click="emit('viewConversations', queue)"
          />
        </div>
      </article>
    </div>
  </div>
</template>
