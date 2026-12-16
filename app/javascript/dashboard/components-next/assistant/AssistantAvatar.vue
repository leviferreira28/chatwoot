<script setup>
import { assistantProfile } from 'dashboard/composables/useAssistant';

// The mascot's picture, or a sparkle while none was sent in Settings › IA
defineProps({
  size: { type: String, default: 'size-7' },
});
</script>

<template>
  <img
    v-if="assistantProfile.avatarUrl"
    :src="assistantProfile.avatarUrl"
    :alt="assistantProfile.name"
    class="object-contain shrink-0"
    :class="size"
  />
  <span
    v-else
    class="grid place-content-center shrink-0 rounded-full bg-n-iris-3 text-n-iris-11"
    :class="size"
  >
    <span class="i-lucide-sparkles size-1/2" />
  </span>
</template>
