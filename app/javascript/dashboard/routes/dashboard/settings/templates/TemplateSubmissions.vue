<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useEmitter } from 'dashboard/composables/emitter';
import { BUS_EVENTS } from 'shared/constants/busEvents';
import TemplateSubmissionsAPI from 'dashboard/api/templateSubmissions';
import Button from 'dashboard/components-next/button/Button.vue';
import { templateStatusClasses } from './templateUtils';

// Templates created in KzChat while Meta reviews them, the rejected ones with Meta's reason
// and a "Corrigir com IA" that reopens them in the editor, and those approved in the last days.
const emit = defineEmits(['fix']);

const RECENT_DAYS = 3;
const SHOWN_STATUSES = [
  'PENDING',
  'IN_APPEAL',
  'REJECTED',
  'PAUSED',
  'DISABLED',
];

const { t, te } = useI18n();
const inboxes = useMapGetter('inboxes/getInboxes');
const submissions = ref([]);

const load = async () => {
  const { data } = await TemplateSubmissionsAPI.get();
  submissions.value = data.payload;
};

const recentLimit = () => Date.now() / 1000 - RECENT_DAYS * 86400;
const visible = computed(() =>
  submissions.value.filter(
    item =>
      SHOWN_STATUSES.includes(item.status) || item.created_at > recentLimit()
  )
);

const inboxName = id => inboxes.value.find(inbox => inbox.id === id)?.name;
const statusLabel = status => {
  const key = `TEMPLATE_EDITOR.STATUSES.${status}`;
  return te(key) ? t(key) : status;
};

useEmitter(BUS_EVENTS.TEMPLATE_STATUS_CHANGED, load);
onMounted(load);

defineExpose({ load });
</script>

<template>
  <div
    v-if="visible.length"
    class="flex flex-col gap-2 p-3 mb-4 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak bg-n-solid-1"
  >
    <span class="flex items-center gap-1.5 text-label text-n-slate-12">
      <span class="i-lucide-send size-4" />
      {{ $t('TEMPLATE_EDITOR.SUBMISSIONS') }}
    </span>
    <div
      v-for="item in visible"
      :key="item.id"
      class="flex flex-wrap items-center gap-x-3 gap-y-1 py-1.5 border-t border-n-weak first:border-t-0 text-label-small"
    >
      <span class="font-mono text-n-slate-12">{{ item.name }}</span>
      <span
        class="px-1.5 py-0.5 rounded-md"
        :class="templateStatusClasses(item.status)"
      >
        {{ statusLabel(item.status) }}
      </span>
      <span class="text-n-slate-11">
        {{ inboxName(item.inbox_id) }}
        <template v-if="item.user_name"> · {{ item.user_name }}</template>
      </span>
      <Button
        v-if="item.status === 'REJECTED'"
        class="ms-auto"
        :label="$t('TEMPLATE_EDITOR.AI.FIX')"
        icon="i-lucide-wand-sparkles"
        xs
        @click="emit('fix', item)"
      />
      <p v-if="item.rejected_reason" class="w-full m-0 text-n-ruby-11">
        {{ $t('TEMPLATE_EDITOR.REASON', { reason: item.rejected_reason }) }}
      </p>
    </div>
  </div>
</template>
