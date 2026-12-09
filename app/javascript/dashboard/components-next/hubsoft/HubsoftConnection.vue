<script setup>
import { computed } from 'vue';
import { formatCurrency, statusClass } from 'dashboard/helper/hubsoft';

// Contract and connection of the service: what the agent checks first when the
// customer says the internet is down.
const props = defineProps({
  service: {
    type: Object,
    required: true,
  },
});

const connectionClass = computed(() => {
  if (props.service.connected === true) return 'bg-n-teal-9/10 text-n-teal-11';
  if (props.service.connected === false) return 'bg-n-ruby-9/10 text-n-ruby-11';
  return 'bg-n-alpha-2 text-n-slate-11';
});
</script>

<template>
  <dl class="grid grid-cols-[auto_1fr] gap-x-3 gap-y-2 text-label-small">
    <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.CONTRACT_STATUS') }}</dt>
    <dd class="justify-self-end">
      <span
        class="px-1.5 py-0.5 rounded"
        :class="statusClass(service.status_key)"
      >
        {{ service.status }}
      </span>
    </dd>
    <dt class="text-n-slate-11">
      {{ $t('HUBSOFT.FIELDS.CONNECTION_STATUS') }}
    </dt>
    <dd class="justify-self-end">
      <span class="px-1.5 py-0.5 rounded" :class="connectionClass">
        {{ service.connection_text || $t('HUBSOFT.NO_CONNECTION_DATA') }}
      </span>
    </dd>
    <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.PLAN') }}</dt>
    <dd class="text-n-slate-12 text-end">
      {{
        $t('HUBSOFT.PLAN_PRICE', {
          plan: service.plan,
          price: formatCurrency(service.price),
        })
      }}
    </dd>
    <template v-if="service.login">
      <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.LOGIN') }}</dt>
      <dd class="text-n-slate-12 text-end break-all">{{ service.login }}</dd>
    </template>
    <template v-if="service.last_ip">
      <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.IP') }}</dt>
      <dd class="text-n-slate-12 text-end tabular-nums">
        {{ service.last_ip }}
      </dd>
    </template>
    <template v-if="service.address">
      <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.ADDRESS') }}</dt>
      <dd class="text-n-slate-12 text-end">{{ service.address }}</dd>
    </template>
  </dl>
</template>
