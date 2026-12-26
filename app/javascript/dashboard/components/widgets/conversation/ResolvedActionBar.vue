<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';

// Shown instead of the reply box once the conversation is resolved: it can be read, and
// answering means reopening it first
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const store = useStore();
const isBusy = ref(false);

const reopen = async () => {
  isBusy.value = true;
  try {
    await store.dispatch('toggleStatus', {
      conversationId: props.conversation.id,
      status: 'open',
    });
  } catch (error) {
    useAlert(t('CONVERSATION_RESOLVED.ERROR'));
  } finally {
    isBusy.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-wrap items-center justify-between gap-3 mx-2 my-2 px-4 py-3 rounded-xl bg-n-solid-2 outline outline-1 outline-n-weak"
  >
    <div class="flex items-center gap-2 min-w-0">
      <span class="size-4 flex-shrink-0 text-n-slate-11 i-lucide-lock" />
      <span class="text-sm text-n-slate-12">
        {{ $t('CONVERSATION_RESOLVED.READ_ONLY') }}
      </span>
    </div>
    <Button
      :label="$t('CONVERSATION_RESOLVED.REOPEN')"
      icon="i-lucide-rotate-ccw"
      sm
      :is-loading="isBusy"
      @click="reopen"
    />
  </div>
</template>
