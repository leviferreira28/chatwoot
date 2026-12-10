<script setup>
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useMapGetter } from 'dashboard/composables/store';
import { dynamicTime } from 'shared/helpers/timeHelper';
import { formatCallDuration } from 'dashboard/helper/softphone';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import Button from 'dashboard/components-next/button/Button.vue';

// The agent's latest calls in the phone window: who, when, how long, and a way to call
// back, open the conversation or listen to the recording
defineProps({
  calls: {
    type: Array,
    required: true,
  },
  isLoading: {
    type: Boolean,
    default: false,
  },
  canCall: {
    type: Boolean,
    default: false,
  },
});

const emit = defineEmits(['call']);

const { t } = useI18n();
const router = useRouter();
const accountId = useMapGetter('getCurrentAccountId');

const iconFor = call => {
  if (call.status === 'missed') return 'i-lucide-phone-missed text-n-ruby-11';
  return call.direction === 'inbound'
    ? 'i-lucide-phone-incoming text-n-teal-11'
    : 'i-lucide-phone-outgoing text-n-slate-11';
};

const detailFor = call =>
  call.status === 'missed'
    ? t('SOFTPHONE.HISTORY.MISSED')
    : formatCallDuration(call.duration_seconds);

const openConversation = call => {
  router.push(
    frontendURL(
      conversationUrl({ accountId: accountId.value, id: call.conversation_id })
    )
  );
};
</script>

<template>
  <div class="flex flex-col max-h-80 overflow-y-auto -mx-1">
    <p
      v-if="!isLoading && !calls.length"
      class="mb-0 py-6 text-center text-label-small text-n-slate-11"
    >
      {{ $t('SOFTPHONE.HISTORY.EMPTY') }}
    </p>
    <div
      v-for="call in calls"
      :key="call.id"
      class="flex items-center gap-2 px-1 py-2 border-b border-n-weak last:border-b-0"
    >
      <span class="size-4 flex-shrink-0" :class="iconFor(call)" />
      <div class="flex flex-col flex-1 min-w-0">
        <span class="text-label text-n-slate-12 truncate">
          {{ call.contact_name || call.phone }}
        </span>
        <span class="text-label-small text-n-slate-11 truncate">
          {{
            $t('SOFTPHONE.HISTORY.WHEN', {
              time: dynamicTime(call.started_at),
              detail: detailFor(call),
            })
          }}
        </span>
      </div>
      <a
        v-if="call.recording_url"
        v-tooltip.top="$t('SOFTPHONE.HISTORY.RECORDING')"
        :href="call.recording_url"
        target="_blank"
        rel="noopener noreferrer"
        class="flex items-center justify-center size-6 rounded-md text-n-slate-11 hover:bg-n-alpha-2"
      >
        <span class="i-lucide-audio-lines size-4" />
      </a>
      <Button
        v-if="call.conversation_id"
        v-tooltip.top="$t('SOFTPHONE.HISTORY.OPEN_CONVERSATION')"
        icon="i-lucide-message-square"
        slate
        ghost
        xs
        @click="openConversation(call)"
      />
      <Button
        v-tooltip.top="$t('SOFTPHONE.HISTORY.CALL_BACK')"
        icon="i-lucide-phone"
        :disabled="!canCall"
        slate
        ghost
        xs
        @click="emit('call', call.phone)"
      />
    </div>
  </div>
</template>
