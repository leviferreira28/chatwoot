<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';
import { CLOSE_MODES, agentCloseModes } from 'dashboard/helper/closeModes';

// Which ways of closing a conversation agents may use; administrators always use all.
// At least one stays on, so agents can still close.
const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const LABELS = {
  default: 'CONVERSATION.CLOSE_DIALOG.DEFAULT',
  farewell: 'CONVERSATION.CLOSE_DIALOG.FAREWELL',
  direct: 'CONVERSATION.CLOSE_DIALOG.DIRECT',
};

const selected = ref(agentCloseModes(currentAccount.value?.settings));
const isSaving = ref(false);

watch(currentAccount, account => {
  selected.value = agentCloseModes(account?.settings);
});

const toggle = async (mode, checked) => {
  const previous = selected.value;
  const next = CLOSE_MODES.filter(key =>
    key === mode ? checked : previous.includes(key)
  );
  if (!next.length) {
    useAlert(t('AGENT_CLOSE_MODES.KEEP_ONE'));
    return;
  }

  selected.value = next;
  isSaving.value = true;
  try {
    await updateAccount({ agent_close_modes: next }, { silent: true });
    useAlert(t('AGENT_CLOSE_MODES.SAVED'));
  } catch (error) {
    selected.value = previous;
    useAlert(t('AGENT_CLOSE_MODES.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-3 w-full px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ t('AGENT_CLOSE_MODES.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('AGENT_CLOSE_MODES.NOTE') }}
      </p>
    </div>
    <label
      v-for="mode in CLOSE_MODES"
      :key="mode"
      class="flex items-center gap-2 text-body-main text-n-slate-12 cursor-pointer"
    >
      <Checkbox
        :model-value="selected.includes(mode)"
        :disabled="isSaving"
        @update:model-value="value => toggle(mode, value)"
      />
      {{ t(LABELS[mode]) }}
    </label>
  </div>
</template>
