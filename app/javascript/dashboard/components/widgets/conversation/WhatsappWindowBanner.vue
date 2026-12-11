<script setup>
// Shown on official WhatsApp conversations whose 24 hour window is over, like ChatMix:
// templates start the conversation again; with hybrid mode, the typed message can also
// go out through the linked unofficial connection, which has no window.
defineProps({
  hybrid: { type: Boolean, default: false },
  canSendLinked: { type: Boolean, default: false },
  hasTemplates: { type: Boolean, default: false },
});

const emit = defineEmits(['sendLinked', 'sendTemplate']);
</script>

<template>
  <div class="flex flex-col border-b border-n-weak text-sm">
    <p
      class="flex items-center gap-2 mb-0 px-4 py-2 bg-n-iris-9/10 text-n-iris-11"
    >
      <span class="i-lucide-sliders-horizontal size-4 flex-shrink-0" />
      {{ $t('WHATSAPP_WINDOW.WABA_NOTE') }}
    </p>
    <div
      class="flex flex-wrap items-center gap-3 px-4 py-2 bg-n-amber-9/10 text-n-slate-12"
    >
      <span class="i-lucide-hourglass size-5 flex-shrink-0 text-n-amber-11" />
      <p class="flex-1 min-w-60 mb-0 text-n-slate-11">
        <strong class="text-n-slate-12">
          {{ $t('WHATSAPP_WINDOW.CLOSED') }}
        </strong>
        {{
          hybrid
            ? $t('WHATSAPP_WINDOW.HYBRID_HINT')
            : $t('WHATSAPP_WINDOW.TEMPLATE_HINT')
        }}
      </p>
      <div class="flex flex-wrap gap-2">
        <button
          v-if="hybrid"
          type="button"
          class="inline-flex items-center gap-1.5 h-8 px-3 rounded-lg border border-n-teal-9/40 text-n-teal-11 bg-n-solid-1 enabled:hover:bg-n-teal-9/10 disabled:opacity-50 disabled:cursor-not-allowed"
          :disabled="!canSendLinked"
          @click="emit('sendLinked')"
        >
          <span class="i-lucide-route size-4" />
          {{ $t('WHATSAPP_WINDOW.SEND_LINKED') }}
        </button>
        <button
          v-if="hasTemplates"
          type="button"
          class="inline-flex items-center gap-1.5 h-8 px-3 rounded-lg border border-n-amber-9/40 text-n-amber-11 bg-n-solid-1 hover:bg-n-amber-9/10"
          @click="emit('sendTemplate')"
        >
          <span class="i-lucide-book-open size-4" />
          {{ $t('WHATSAPP_WINDOW.SEND_TEMPLATE') }}
        </button>
      </div>
    </div>
  </div>
</template>
