<script setup>
import { computed, onMounted, ref } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import SipExtensionsAPI from 'dashboard/api/sipExtensions';
import Button from 'dashboard/components-next/button/Button.vue';

// Colleagues' extensions with their presence: call one, or during a call talk to them
// first or transfer straight to them
defineProps({
  isInCall: {
    type: Boolean,
    default: false,
  },
  canCall: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['call', 'consult', 'transfer']);

const PRESENCE_CLASSES = {
  online: 'bg-n-teal-9',
  busy: 'bg-n-amber-9',
  offline: 'bg-n-slate-8',
};

const agents = useMapGetter('agents/getAgents');

const extensions = ref([]);
const search = ref('');
const isLoading = ref(true);

const presenceOf = userId =>
  agents.value.find(agent => agent.id === userId)?.availability_status ||
  'offline';

const filtered = computed(() => {
  const term = search.value.trim().toLowerCase();
  return extensions.value.filter(
    item =>
      !term ||
      item.name.toLowerCase().includes(term) ||
      item.extension.includes(term)
  );
});

onMounted(async () => {
  try {
    const response = await SipExtensionsAPI.get();
    extensions.value = response.data.payload;
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <div class="flex flex-col gap-2">
    <input
      v-model="search"
      type="search"
      class="!mb-0 !py-1.5 text-label-small"
      :placeholder="$t('SOFTPHONE.EXTENSIONS.SEARCH')"
    />
    <div class="flex flex-col max-h-64 overflow-y-auto -mx-1">
      <p
        v-if="!isLoading && !filtered.length"
        class="mb-0 py-6 text-center text-label-small text-n-slate-11"
      >
        {{ $t('SOFTPHONE.EXTENSIONS.EMPTY') }}
      </p>
      <div
        v-for="item in filtered"
        :key="item.user_id"
        class="flex items-center gap-2 px-1 py-1.5 border-b border-n-weak last:border-b-0"
      >
        <span
          class="size-2 flex-shrink-0 rounded-full"
          :class="PRESENCE_CLASSES[presenceOf(item.user_id)]"
        />
        <div class="flex flex-col flex-1 min-w-0">
          <span class="text-label text-n-slate-12 truncate">
            {{ item.name }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ $t('SOFTPHONE.EXTENSIONS.NUMBER', { number: item.extension }) }}
          </span>
        </div>
        <template v-if="isInCall">
          <Button
            v-tooltip.top="$t('SOFTPHONE.CALL.CONSULT_FIRST')"
            icon="i-lucide-messages-square"
            slate
            ghost
            xs
            @click="emit('consult', item.extension)"
          />
          <Button
            v-tooltip.top="$t('SOFTPHONE.CALL.TRANSFER_DIRECT')"
            icon="i-lucide-phone-forwarded"
            slate
            ghost
            xs
            @click="emit('transfer', item.extension)"
          />
        </template>
        <Button
          v-else
          v-tooltip.top="$t('SOFTPHONE.CALL.DIAL')"
          icon="i-lucide-phone"
          :disabled="!canCall"
          slate
          ghost
          xs
          @click="emit('call', item.extension)"
        />
      </div>
    </div>
  </div>
</template>
