<script setup>
import { computed, toRef } from 'vue';
import {
  useChannelIcon,
  useChannelBrandIcon,
  whatsappQrEngineIcon,
} from './provider';
import Icon from 'next/icon/Icon.vue';

const props = defineProps({
  inbox: {
    type: Object,
    required: true,
  },
  // When true, render the full-color brand icon (when one exists for the
  // channel type) and fall back to the monochrome glyph otherwise.
  useBrandIcon: {
    type: Boolean,
    default: false,
  },
});

defineOptions({ inheritAttrs: false });

const inboxRef = toRef(props, 'inbox');

const channelIcon = useChannelIcon(inboxRef);
const brandIcon = useChannelBrandIcon(inboxRef);

const icon = computed(() =>
  props.useBrandIcon && brandIcon.value ? brandIcon.value : channelIcon.value
);
// The QR code engines keep their color only where brand colors are asked for
const brandColor = computed(() =>
  props.useBrandIcon ? whatsappQrEngineIcon(inboxRef.value)?.color : null
);
</script>

<template>
  <span class="inline-flex" v-bind="$attrs">
    <Icon :icon="icon" class="size-full" :class="brandColor" />
  </span>
</template>
