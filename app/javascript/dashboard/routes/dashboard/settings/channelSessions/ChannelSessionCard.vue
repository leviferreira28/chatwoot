<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { getInboxIdentifier } from 'dashboard/helper/inbox';
import { messageStamp } from 'shared/helpers/timeHelper';
import { SESSION_STATUS, channelKind } from 'dashboard/helper/channelSessions';
import ChannelIcon from 'next/icon/ChannelIcon.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// One channel of "Canais / Sessões": status, number or address, last change, hybrid role
// and the action that fits (disconnect a QR session, or open the channel to connect it)
const props = defineProps({
  channel: { type: Object, required: true },
  inbox: { type: Object, required: true },
  isBusy: { type: Boolean, default: false },
  // Another active inbox of the same WhatsApp number can receive its conversations
  canMigrate: { type: Boolean, default: false },
});

const emit = defineEmits(['disconnect', 'open', 'migrate']);

const { t } = useI18n();

const STATUS_STYLES = {
  [SESSION_STATUS.CONNECTED]: {
    chip: 'bg-n-teal-9/10 text-n-teal-11',
    icon: 'i-lucide-wifi text-n-teal-10',
  },
  [SESSION_STATUS.CONNECTING]: {
    chip: 'bg-n-amber-9/10 text-n-amber-11',
    icon: 'i-lucide-wifi text-n-amber-10',
  },
  [SESSION_STATUS.DISCONNECTED]: {
    chip: 'bg-n-ruby-9/10 text-n-ruby-11',
    icon: 'i-lucide-wifi-off text-n-ruby-10',
  },
  [SESSION_STATUS.PAUSED]: {
    chip: 'bg-n-slate-9/10 text-n-slate-11',
    icon: 'i-lucide-pause text-n-slate-10',
  },
};

const isQrSession = computed(() => !!props.channel.provider);
const isConnected = computed(
  () => props.channel.status === SESSION_STATUS.CONNECTED
);
const statusStyle = computed(
  () =>
    STATUS_STYLES[props.channel.status] ||
    STATUS_STYLES[SESSION_STATUS.CONNECTED]
);
const statusLabels = computed(() => ({
  [SESSION_STATUS.CONNECTED]: t('CHANNEL_SESSIONS.STATUS.CONNECTED'),
  [SESSION_STATUS.CONNECTING]: t('CHANNEL_SESSIONS.STATUS.CONNECTING'),
  [SESSION_STATUS.DISCONNECTED]: t('CHANNEL_SESSIONS.STATUS.DISCONNECTED'),
  [SESSION_STATUS.PAUSED]: t('CHANNEL_SESSIONS.STATUS.PAUSED'),
}));
const identifier = computed(
  () => props.channel.phone_number || getInboxIdentifier(props.inbox)
);
const changedAt = computed(() =>
  props.channel.changed_at
    ? messageStamp(props.channel.changed_at, 'dd/MM/yyyy HH:mm')
    : ''
);
</script>

<template>
  <article
    class="flex flex-col rounded-xl border border-n-weak bg-n-solid-1 shadow-sm"
  >
    <header class="flex items-center gap-3 p-4 border-b border-n-weak">
      <span
        class="grid place-content-center size-10 flex-shrink-0 rounded-full bg-n-alpha-2"
      >
        <ChannelIcon :inbox="inbox" use-brand-icon class="size-6" />
      </span>
      <div class="flex flex-col min-w-0">
        <span
          class="text-heading-3 text-n-slate-12 truncate"
          :title="channel.name"
        >
          {{ channel.name }}
        </span>
        <span class="text-label-small text-n-slate-11">
          {{
            $t('CHANNEL_SESSIONS.SUBTITLE', {
              id: channel.id,
              kind: channelKind(channel),
            })
          }}
        </span>
      </div>
    </header>

    <div class="flex flex-col flex-1 gap-1.5 p-4">
      <div class="flex items-center gap-2">
        <span class="size-5 flex-shrink-0" :class="statusStyle.icon" />
        <span
          class="px-2 py-0.5 rounded-full text-label-small font-medium uppercase"
          :class="statusStyle.chip"
        >
          {{ statusLabels[channel.status] }}
        </span>
      </div>
      <span
        v-if="identifier"
        class="text-sm text-n-slate-11 truncate tabular-nums"
        :title="identifier"
      >
        {{ identifier }}
      </span>
      <span v-if="changedAt" class="text-label-small text-n-slate-11">
        {{ $t('CHANNEL_SESSIONS.UPDATED_AT', { date: changedAt }) }}
      </span>
      <div
        v-if="channel.hybrid || channel.transport_for"
        class="flex flex-wrap gap-1.5 pt-1"
      >
        <span
          v-if="channel.hybrid"
          v-tooltip.top="$t('CHANNEL_SESSIONS.HYBRID_HINT')"
          class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full border border-n-iris-9/30 text-label-small text-n-iris-11"
        >
          <span class="i-lucide-shuffle size-3" />
          {{ $t('CHANNEL_SESSIONS.HYBRID') }}
        </span>
        <span
          v-if="channel.transport_for"
          v-tooltip.top="
            $t('CHANNEL_SESSIONS.TRANSPORT_HINT', {
              name: channel.transport_for,
            })
          "
          class="inline-flex items-center gap-1 px-2 py-0.5 rounded-full border border-n-iris-9/30 text-label-small text-n-iris-11"
        >
          <span class="i-lucide-link size-3" />
          {{ $t('CHANNEL_SESSIONS.TRANSPORT') }}
        </span>
      </div>
    </div>

    <footer class="flex justify-center gap-2 p-3 border-t border-n-weak">
      <Button
        v-if="isQrSession && isConnected"
        :label="$t('CHANNEL_SESSIONS.DISCONNECT')"
        icon="i-lucide-unplug"
        ruby
        sm
        :is-loading="isBusy"
        @click="emit('disconnect', channel)"
      />
      <Button
        v-else-if="!isConnected && channel.status !== SESSION_STATUS.PAUSED"
        :label="$t('CHANNEL_SESSIONS.CONNECT')"
        icon="i-lucide-plug"
        teal
        sm
        @click="emit('open', channel)"
      />
      <Button
        :label="$t('CHANNEL_SESSIONS.SETTINGS')"
        icon="i-lucide-settings"
        slate
        faded
        sm
        @click="emit('open', channel)"
      />
      <Button
        v-if="canMigrate"
        v-tooltip.top="$t('INBOX_MIGRATION.ACTION')"
        :aria-label="$t('INBOX_MIGRATION.ACTION')"
        icon="i-lucide-arrow-left-right"
        slate
        faded
        sm
        @click="emit('migrate', channel)"
      />
    </footer>
  </article>
</template>
