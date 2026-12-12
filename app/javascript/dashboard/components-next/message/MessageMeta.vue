<script setup>
import { computed } from 'vue';
import { messageTimestamp } from 'shared/helpers/timeHelper';
import { useExactTimestamp } from 'shared/composables/useExactTimestamp';

import MessageStatus from './MessageStatus.vue';
import Icon from 'next/icon/Icon.vue';
import { useInbox } from 'dashboard/composables/useInbox';
import { useMessageContext } from './provider.js';

import { MESSAGE_STATUS, MESSAGE_TYPES } from './constants';

const exactTimestamp = useExactTimestamp({ showSeconds: true });

const {
  isAFacebookInbox,
  isALineChannel,
  isAPIInbox,
  isASmsInbox,
  isATelegramChannel,
  isATwilioChannel,
  isAWebWidgetInbox,
  isAWhatsAppChannel,
  isAnEmailChannel,
  isAnInstagramChannel,
  isATiktokChannel,
} = useInbox();

const {
  status,
  isPrivate,
  createdAt,
  sourceId,
  messageType,
  contentAttributes,
} = useMessageContext();

// Hybrid mode: the message went out through the linked unofficial connection (KzNet)
const HYBRID_TRANSPORT_STATES = ['awaiting_echo', 'sent'];
const sentByHybridTransport = computed(() =>
  HYBRID_TRANSPORT_STATES.includes(contentAttributes.value?.hybridState)
);
// Not confirmed by the linked connection in time, so the official API sent it again
const resentOfficially = computed(
  () => contentAttributes.value?.hybridState === 'official_resent'
);
// The linked connection refused it or was paused, so the official API sent it, with why
const fallbackReason = computed(() =>
  contentAttributes.value?.hybridState === 'official_fallback'
    ? contentAttributes.value?.hybridFallbackReason || ''
    : null
);

const readableTime = computed(() =>
  messageTimestamp(createdAt.value, 'LLL d, h:mm a')
);

const exactTime = computed(() => exactTimestamp(createdAt.value));

const showStatusIndicator = computed(() => {
  if (isPrivate.value) return false;
  // Don't show status for failed messages, we already show error message
  if (status.value === MESSAGE_STATUS.FAILED) return false;
  // Don't show status for deleted messages
  if (contentAttributes.value?.deleted) return false;

  if (messageType.value === MESSAGE_TYPES.OUTGOING) return true;
  if (messageType.value === MESSAGE_TYPES.TEMPLATE) return true;

  return false;
});

const isSent = computed(() => {
  if (!showStatusIndicator.value) return false;

  // Messages will be marked as sent for the Email channel if they have a source ID.
  if (isAnEmailChannel.value) return !!sourceId.value;

  if (
    isAWhatsAppChannel.value ||
    isATwilioChannel.value ||
    isAFacebookInbox.value ||
    isASmsInbox.value ||
    isATelegramChannel.value ||
    isAnInstagramChannel.value ||
    isATiktokChannel.value
  ) {
    return sourceId.value && status.value === MESSAGE_STATUS.SENT;
  }

  // API inbox messages use real sent/delivered/read status values from the external system.
  if (isAPIInbox.value) return status.value === MESSAGE_STATUS.SENT;

  // All messages will be mark as sent for the Line channel, as there is no source ID.
  if (isALineChannel.value) return true;

  return false;
});

const isDelivered = computed(() => {
  if (!showStatusIndicator.value) return false;

  if (
    isAWhatsAppChannel.value ||
    isATwilioChannel.value ||
    isASmsInbox.value ||
    isAFacebookInbox.value ||
    isAnInstagramChannel.value ||
    isATiktokChannel.value
  ) {
    return sourceId.value && status.value === MESSAGE_STATUS.DELIVERED;
  }
  // API inbox messages use real delivered status from the external system.
  if (isAPIInbox.value) return status.value === MESSAGE_STATUS.DELIVERED;
  // All messages marked as delivered for the web widget inbox once they are sent.
  if (isAWebWidgetInbox.value) {
    return status.value === MESSAGE_STATUS.SENT;
  }
  if (isALineChannel.value) {
    return status.value === MESSAGE_STATUS.DELIVERED;
  }

  return false;
});

const isRead = computed(() => {
  if (!showStatusIndicator.value) return false;

  if (
    isAWhatsAppChannel.value ||
    isATwilioChannel.value ||
    isAFacebookInbox.value ||
    isAnInstagramChannel.value ||
    isATiktokChannel.value
  ) {
    return sourceId.value && status.value === MESSAGE_STATUS.READ;
  }

  if (isAWebWidgetInbox.value || isAPIInbox.value) {
    return status.value === MESSAGE_STATUS.READ;
  }

  return false;
});

const statusToShow = computed(() => {
  if (isRead.value) return MESSAGE_STATUS.READ;
  if (isDelivered.value) return MESSAGE_STATUS.DELIVERED;
  if (isSent.value) return MESSAGE_STATUS.SENT;

  return MESSAGE_STATUS.PROGRESS;
});
</script>

<template>
  <div class="text-xs flex items-center gap-1.5">
    <span
      v-if="resentOfficially"
      v-tooltip.top="$t('HYBRID_TAG.RESENT_TOOLTIP')"
      class="inline-flex items-center gap-0.5 px-1 rounded bg-n-amber-9/15 text-n-amber-11 text-xxs font-medium"
    >
      <Icon icon="i-lucide-refresh-cw" class="size-2.5" />
      {{ $t('HYBRID_TAG.RESENT') }}
    </span>
    <span
      v-if="fallbackReason !== null"
      v-tooltip.top="
        $t('HYBRID_TAG.FALLBACK_TOOLTIP', { reason: fallbackReason })
      "
      class="inline-flex items-center gap-0.5 px-1 rounded bg-n-amber-9/15 text-n-amber-11 text-xxs font-medium"
    >
      <Icon icon="i-lucide-badge-check" class="size-2.5" />
      {{ $t('HYBRID_TAG.FALLBACK') }}
    </span>
    <span
      v-if="sentByHybridTransport"
      v-tooltip.top="$t('HYBRID_TAG.TOOLTIP')"
      class="inline-flex items-center gap-0.5 px-1 rounded bg-n-iris-9/15 text-n-iris-11 text-xxs font-medium"
    >
      <Icon icon="i-lucide-shuffle" class="size-2.5" />
      {{ $t('HYBRID_TAG.LABEL') }}
    </span>
    <div class="inline">
      <time
        v-tooltip.top="{
          content: exactTime,
          delay: { show: 500, hide: 0 },
        }"
        class="inline"
      >
        {{ readableTime }}
      </time>
    </div>
    <Icon v-if="isPrivate" icon="i-lucide-lock-keyhole" class="size-3" />
    <MessageStatus v-if="showStatusIndicator" :status="statusToShow" />
  </div>
</template>
`
