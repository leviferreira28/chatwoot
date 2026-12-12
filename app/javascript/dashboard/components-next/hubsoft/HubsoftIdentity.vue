<script setup>
import { computed, ref } from 'vue';
import { identityRows } from 'dashboard/helper/hubsoftIdentity';

// Data to confirm the customer's identity (birth date, mother's and father's names, RG),
// hidden until the agent opens it so it doesn't sit on screen during the whole service
const props = defineProps({
  identity: {
    type: Object,
    default: () => ({}),
  },
});

const LABELS = {
  birth_date: 'HUBSOFT.IDENTITY.BIRTH_DATE',
  mother_name: 'HUBSOFT.IDENTITY.MOTHER_NAME',
  father_name: 'HUBSOFT.IDENTITY.FATHER_NAME',
  rg: 'HUBSOFT.IDENTITY.RG',
};

const isOpen = ref(false);
const rows = computed(() => identityRows(props.identity));
</script>

<template>
  <div
    class="flex flex-col gap-1.5 p-2.5 rounded-lg border border-n-weak bg-n-alpha-1"
  >
    <button
      type="button"
      class="flex items-center justify-between gap-2 text-start text-label-small text-n-slate-11 hover:text-n-slate-12"
      :disabled="!rows.length"
      @click="isOpen = !isOpen"
    >
      <span class="flex items-center gap-1.5">
        <span class="i-lucide-shield-check size-3.5" />
        {{ $t('HUBSOFT.IDENTITY.TITLE') }}
      </span>
      <span v-if="!rows.length">{{ $t('HUBSOFT.IDENTITY.EMPTY') }}</span>
      <span
        v-else
        class="size-3.5"
        :class="isOpen ? 'i-lucide-eye-off' : 'i-lucide-eye'"
      />
    </button>
    <dl
      v-if="isOpen && rows.length"
      class="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1.5 mb-0 text-label-small"
    >
      <template v-for="row in rows" :key="row.field">
        <dt class="text-n-slate-11">{{ $t(LABELS[row.field]) }}</dt>
        <dd class="text-n-slate-12 font-medium">{{ row.value }}</dd>
      </template>
    </dl>
  </div>
</template>
