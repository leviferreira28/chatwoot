<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// Whether agents may hand a conversation back to the bot ("Enviar para o robô");
// administrators always can. On by default.
const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const agentsAllowed = account =>
  account?.settings?.agents_hand_to_bot !== false;

const enabled = ref(agentsAllowed(currentAccount.value));
const isSaving = ref(false);

watch(currentAccount, account => {
  enabled.value = agentsAllowed(account);
});

const save = async value => {
  enabled.value = value;
  isSaving.value = true;
  try {
    await updateAccount({ agents_hand_to_bot: value }, { silent: true });
    useAlert(t('HAND_TO_BOT_PERMISSION.SAVED'));
  } catch (error) {
    enabled.value = !value;
    useAlert(t('HAND_TO_BOT_PERMISSION.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex items-start justify-between gap-4 w-full px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ t('HAND_TO_BOT_PERMISSION.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('HAND_TO_BOT_PERMISSION.NOTE') }}
      </p>
    </div>
    <Switch
      :model-value="enabled"
      :disabled="isSaving"
      class="flex-shrink-0 mt-1"
      @update:model-value="save"
    />
  </div>
</template>
