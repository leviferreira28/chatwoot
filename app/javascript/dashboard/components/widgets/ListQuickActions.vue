<script setup>
import { computed, onBeforeUnmount, onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import WhatsappConnectionsAPI from 'dashboard/api/whatsappConnections';

// Shortcuts above the conversation list, like ZPRO's: search inside messages, how many
// WhatsApp numbers are connected, refresh the list, show only conversations on hold or
// with a pending return, and send one message to many conversations in progress
const props = defineProps({
  onHoldOnly: { type: Boolean, default: false },
  callbackOnly: { type: Boolean, default: false },
  isRefreshing: { type: Boolean, default: false },
});
const emit = defineEmits([
  'update:onHoldOnly',
  'update:callbackOnly',
  'refresh',
  'bulkMessage',
]);

const CONNECTIONS_REFRESH_MS = 60000;

const { t } = useI18n();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');

const connections = ref([]);
let timer = null;

const connected = computed(() =>
  connections.value.filter(item => item.status === 'connected')
);
const offline = computed(() =>
  connections.value.filter(item => item.status !== 'connected')
);
const countLabel = computed(() =>
  offline.value.length
    ? `${connected.value.length}/${connections.value.length}`
    : String(connected.value.length)
);
const connectionsTooltip = computed(() => {
  const lines = [
    t('LIST_QUICK_ACTIONS.CONNECTED', { count: connected.value.length }),
  ];
  if (offline.value.length) {
    lines.push(
      t('LIST_QUICK_ACTIONS.OFFLINE', {
        names: offline.value.map(item => item.name).join(', '),
      })
    );
  }
  return lines.join(' · ');
});

const loadConnections = async () => {
  try {
    const { data } = await WhatsappConnectionsAPI.get();
    connections.value = data.payload;
  } catch (error) {
    // The indicator simply keeps the last known state
  }
};

const searchMessages = () =>
  router.push({ name: 'search', params: { accountId: accountId.value } });

const buttonClass =
  'relative grid place-content-center h-7 min-w-7 px-1.5 rounded-lg outline outline-1 -outline-offset-1 transition-colors';

onMounted(() => {
  loadConnections();
  timer = setInterval(loadConnections, CONNECTIONS_REFRESH_MS);
});
onBeforeUnmount(() => clearInterval(timer));
</script>

<template>
  <div class="flex items-center gap-1.5 px-3 pb-2">
    <button
      v-tooltip.top="$t('LIST_QUICK_ACTIONS.SEARCH')"
      type="button"
      :class="buttonClass"
      class="text-n-slate-11 outline-n-weak hover:bg-n-alpha-2"
      :aria-label="$t('LIST_QUICK_ACTIONS.SEARCH')"
      @click="searchMessages"
    >
      <span class="i-lucide-message-square-text size-4" />
    </button>
    <button
      v-if="connections.length"
      v-tooltip.top="connectionsTooltip"
      type="button"
      :class="buttonClass"
      class="flex items-center gap-1 text-xs font-medium outline-n-weak hover:bg-n-alpha-2"
      :aria-label="connectionsTooltip"
      @click="loadConnections"
    >
      <span
        class="flex items-center gap-1"
        :class="offline.length ? 'text-n-ruby-11' : 'text-n-teal-11'"
      >
        <span
          class="size-4"
          :class="offline.length ? 'i-lucide-wifi-off' : 'i-lucide-wifi'"
        />
        {{ countLabel }}
      </span>
    </button>
    <button
      v-tooltip.top="$t('LIST_QUICK_ACTIONS.REFRESH')"
      type="button"
      :class="buttonClass"
      class="text-n-slate-11 outline-n-weak hover:bg-n-alpha-2"
      :aria-label="$t('LIST_QUICK_ACTIONS.REFRESH')"
      @click="emit('refresh')"
    >
      <span
        class="i-lucide-refresh-cw size-4"
        :class="{ 'animate-spin': isRefreshing }"
      />
    </button>
    <button
      v-tooltip.top="$t('LIST_QUICK_ACTIONS.ON_HOLD')"
      type="button"
      :class="[
        buttonClass,
        props.onHoldOnly
          ? 'bg-n-amber-3 text-n-amber-11 outline-n-amber-7'
          : 'text-n-slate-11 outline-n-weak hover:bg-n-alpha-2',
      ]"
      :aria-label="$t('LIST_QUICK_ACTIONS.ON_HOLD')"
      :aria-pressed="props.onHoldOnly"
      @click="emit('update:onHoldOnly', !props.onHoldOnly)"
    >
      <span class="i-lucide-pause size-4" />
    </button>
    <button
      v-tooltip.top="$t('LIST_QUICK_ACTIONS.CALLBACK')"
      type="button"
      :class="[
        buttonClass,
        props.callbackOnly
          ? 'bg-n-ruby-3 text-n-ruby-11 outline-n-ruby-7'
          : 'text-n-slate-11 outline-n-weak hover:bg-n-alpha-2',
      ]"
      :aria-label="$t('LIST_QUICK_ACTIONS.CALLBACK')"
      :aria-pressed="props.callbackOnly"
      @click="emit('update:callbackOnly', !props.callbackOnly)"
    >
      <span class="i-lucide-bell-ring size-4" />
    </button>
    <button
      v-tooltip.top="$t('LIST_QUICK_ACTIONS.BULK_MESSAGE')"
      type="button"
      :class="buttonClass"
      class="text-n-slate-11 outline-n-weak hover:bg-n-alpha-2"
      :aria-label="$t('LIST_QUICK_ACTIONS.BULK_MESSAGE')"
      @click="emit('bulkMessage')"
    >
      <span class="i-lucide-megaphone size-4" />
    </button>
  </div>
</template>
