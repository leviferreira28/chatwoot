<script setup>
import { watch } from 'vue';
import { useRoute } from 'vue-router';
import { onKeyStroke } from '@vueuse/core';
import SearchView from 'dashboard/modules/search/components/SearchView.vue';

// The message search of the conversation list as a floating window, over the list instead
// of a page of its own: it closes on Esc, on its ×, on the backdrop or when a result opens
const isOpen = defineModel({ type: Boolean, default: false });

const route = useRoute();
const close = () => {
  isOpen.value = false;
};

watch(() => route.fullPath, close);
onKeyStroke('Escape', () => isOpen.value && close());
</script>

<template>
  <Teleport to="body">
    <div
      v-if="isOpen"
      class="fixed inset-0 z-50 flex items-center justify-center p-4 bg-n-alpha-black1 backdrop-blur-sm"
      @click.self="close"
    >
      <div
        role="dialog"
        aria-modal="true"
        :aria-label="$t('LIST_QUICK_ACTIONS.SEARCH')"
        class="relative flex flex-col w-full max-w-4xl h-[80vh] overflow-hidden rounded-2xl bg-n-surface-1 shadow-2xl outline outline-1 outline-n-weak"
      >
        <div class="flex items-center justify-between gap-2 px-5 pt-4">
          <h2 class="m-0 text-heading-2 text-n-slate-12">
            {{ $t('LIST_QUICK_ACTIONS.SEARCH') }}
          </h2>
          <button
            type="button"
            class="grid place-content-center size-8 rounded-lg text-n-slate-11 hover:bg-n-alpha-2"
            :aria-label="$t('DIALOG.BUTTONS.CLOSE')"
            @click="close"
          >
            <span class="i-lucide-x size-4" />
          </button>
        </div>
        <SearchView embedded class="flex-1 min-h-0" @close="close" />
      </div>
    </div>
  </Teleport>
</template>
