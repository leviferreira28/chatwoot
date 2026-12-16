<script setup>
import { computed } from 'vue';
import {
  debtSummary,
  formatCurrency,
  formatDueDate,
} from 'dashboard/helper/hubsoft';

// A suspended service at a glance, by the payment promise: why it is suspended, what is
// overdue and since when, and the last connection
const props = defineProps({
  service: { type: Object, required: true },
  invoices: { type: Array, default: () => [] },
});

const summary = computed(() => debtSummary(props.invoices));
</script>

<template>
  <div
    class="flex flex-col gap-1.5 p-3 rounded-lg bg-n-ruby-3 text-n-ruby-12 outline outline-1 -outline-offset-1 outline-n-ruby-6"
  >
    <span class="flex items-center gap-1.5 text-label font-semibold">
      <span class="i-lucide-octagon-pause size-4 text-n-ruby-11" />
      {{ service.status }}
    </span>
    <dl class="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1 m-0 text-label-small">
      <template v-if="summary.overdueCount">
        <dt class="text-n-ruby-11">{{ $t('HUBSOFT.SUSPENSION.OVERDUE') }}</dt>
        <dd class="m-0">
          {{
            $t('HUBSOFT.SUSPENSION.OVERDUE_VALUE', {
              count: summary.overdueCount,
              total: formatCurrency(summary.overdueTotal),
            })
          }}
        </dd>
        <dt class="text-n-ruby-11">{{ $t('HUBSOFT.SUSPENSION.OLDEST') }}</dt>
        <dd class="m-0">
          {{
            $t('HUBSOFT.SUSPENSION.OLDEST_VALUE', {
              date: formatDueDate(summary.oldestDueDate),
              days: summary.daysOverdue,
            })
          }}
        </dd>
      </template>
      <template v-else>
        <dt class="text-n-ruby-11">{{ $t('HUBSOFT.SUSPENSION.OVERDUE') }}</dt>
        <dd class="m-0">{{ $t('HUBSOFT.SUSPENSION.NO_OVERDUE') }}</dd>
      </template>
      <dt class="text-n-ruby-11">{{ $t('HUBSOFT.SUSPENSION.CONNECTION') }}</dt>
      <dd class="m-0">
        {{ service.connection_text || $t('HUBSOFT.NO_CONNECTION_DATA') }}
      </dd>
    </dl>
  </div>
</template>
