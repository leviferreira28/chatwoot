<script setup>
import { ref, watch } from 'vue';
import HubsoftAPI from 'dashboard/api/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';

// Connection log (extrato de conexão) of the service login: when each session started and
// ended, with IP, MAC and traffic. Loaded on demand, it is a slow query on HubSoft.
const props = defineProps({
  login: { type: String, required: true },
});

const records = ref(null);
const totals = ref(null);
const isLoading = ref(false);
const errorMessage = ref('');

const formatTraffic = megabytes => {
  const value = Number(megabytes) || 0;
  return value >= 1024
    ? `${(value / 1024).toFixed(1)} GB`
    : `${value.toFixed(0)} MB`;
};

const load = async () => {
  isLoading.value = true;
  errorMessage.value = '';
  try {
    const { data } = await HubsoftAPI.connectionLog(props.login);
    records.value = data.payload;
    totals.value = data.totals;
  } catch (error) {
    records.value = null;
    errorMessage.value = error?.response?.data?.error || '';
  } finally {
    isLoading.value = false;
  }
};

watch(
  () => props.login,
  () => {
    records.value = null;
    totals.value = null;
  }
);
</script>

<template>
  <div class="flex flex-col gap-2">
    <Button
      :label="$t('HUBSOFT.CONNECTION_LOG.BUTTON')"
      icon="i-lucide-activity"
      :is-loading="isLoading"
      slate
      faded
      sm
      @click="load"
    />
    <p v-if="errorMessage" class="mb-0 text-label-small text-n-ruby-11">
      {{ errorMessage }}
    </p>
    <template v-if="records">
      <p v-if="!records.length" class="mb-0 text-label-small text-n-slate-11">
        {{ $t('HUBSOFT.CONNECTION_LOG.EMPTY') }}
      </p>
      <p v-if="totals" class="mb-0 text-label-small text-n-slate-11">
        {{
          $t('HUBSOFT.CONNECTION_LOG.TOTALS', {
            count: totals.connections,
            download: formatTraffic(totals.download_mb),
            upload: formatTraffic(totals.upload_mb),
          })
        }}
      </p>
      <div
        v-for="(record, index) in records"
        :key="index"
        class="flex flex-col gap-0.5 p-2 rounded-lg border border-n-weak bg-n-alpha-1 text-label-small"
      >
        <div class="flex items-center justify-between gap-2">
          <span class="text-n-slate-12 tabular-nums">
            {{ record.started_at }}
          </span>
          <span
            class="px-1.5 rounded"
            :class="
              record.stopped_at
                ? 'bg-n-alpha-2 text-n-slate-11'
                : 'bg-n-teal-9/10 text-n-teal-11'
            "
          >
            {{
              record.stopped_at
                ? $t('HUBSOFT.CONNECTION_LOG.ENDED', { at: record.stopped_at })
                : $t('HUBSOFT.CONNECTION_LOG.ONLINE')
            }}
          </span>
        </div>
        <span class="text-n-slate-11 tabular-nums">
          {{ record.ip }} · {{ record.mac }}
        </span>
        <span class="text-n-slate-11">
          {{
            $t('HUBSOFT.CONNECTION_LOG.TRAFFIC', {
              download: formatTraffic(record.download_mb),
              upload: formatTraffic(record.upload_mb),
            })
          }}
        </span>
      </div>
    </template>
  </div>
</template>
