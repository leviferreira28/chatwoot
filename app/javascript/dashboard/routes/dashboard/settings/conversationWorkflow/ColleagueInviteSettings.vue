<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import NextButton from 'dashboard/components-next/button/Button.vue';

// "Convidar colega": how many minutes a colleague has to accept an invitation into a
// conversation before it is cancelled by itself (blank keeps 30)
const MIN_MINUTES = 1;
const MAX_MINUTES = 240;
const DEFAULT_MINUTES = 30;

const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const minutes = ref(
  currentAccount.value?.settings?.colleague_invite_minutes ?? null
);
const isSaving = ref(false);

watch(currentAccount, account => {
  minutes.value = account?.settings?.colleague_invite_minutes ?? null;
});

const save = async () => {
  const value = Math.round(Number(minutes.value));
  const inviteMinutes =
    value >= MIN_MINUTES ? Math.min(value, MAX_MINUTES) : null;
  isSaving.value = true;
  try {
    await updateAccount(
      { colleague_invite_minutes: inviteMinutes },
      { silent: true }
    );
    minutes.value = inviteMinutes;
    useAlert(t('COLLEAGUE_INVITATIONS.SETTINGS.SAVED'));
  } catch (error) {
    useAlert(t('COLLEAGUE_INVITATIONS.SETTINGS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-4 w-full px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ t('COLLEAGUE_INVITATIONS.SETTINGS.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('COLLEAGUE_INVITATIONS.SETTINGS.NOTE') }}
      </p>
    </div>
    <label class="flex items-center gap-3 text-body-main text-n-slate-12">
      <input
        v-model="minutes"
        type="number"
        class="!mb-0 !w-24"
        :min="MIN_MINUTES"
        :max="MAX_MINUTES"
        :placeholder="String(DEFAULT_MINUTES)"
      />
      {{ t('COLLEAGUE_INVITATIONS.SETTINGS.MINUTES') }}
    </label>
    <div class="flex justify-end">
      <NextButton
        :label="t('COLLEAGUE_INVITATIONS.SETTINGS.SAVE')"
        :is-loading="isSaving"
        sm
        @click="save"
      />
    </div>
  </div>
</template>
