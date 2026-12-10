<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import {
  closedConversationsLimit,
  MIN_CLOSED_LIMIT,
  MAX_CLOSED_LIMIT,
} from 'dashboard/helper/closedConversations';
import Button from 'dashboard/components-next/button/Button.vue';

// How many resolved conversations the Fechados tab of the list loads
const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const limit = ref(closedConversationsLimit(currentAccount.value));
const isSaving = ref(false);

watch(currentAccount, account => {
  limit.value = closedConversationsLimit(account);
});

const save = async () => {
  const value = Math.min(
    Math.max(Number(limit.value) || MIN_CLOSED_LIMIT, MIN_CLOSED_LIMIT),
    MAX_CLOSED_LIMIT
  );
  isSaving.value = true;
  try {
    await updateAccount(
      { closed_conversations_limit: value },
      { silent: true }
    );
    limit.value = value;
    useAlert(t('CLOSED_CONVERSATIONS.SAVED'));
  } catch (error) {
    useAlert(t('CLOSED_CONVERSATIONS.ERROR'));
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
        {{ t('CLOSED_CONVERSATIONS.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ t('CLOSED_CONVERSATIONS.NOTE') }}
      </p>
    </div>
    <form class="flex items-center gap-2" @submit.prevent="save">
      <input
        v-model.number="limit"
        type="number"
        :min="MIN_CLOSED_LIMIT"
        :max="MAX_CLOSED_LIMIT"
        class="!mb-0 w-28"
      />
      <Button
        type="submit"
        :label="t('CLOSED_CONVERSATIONS.SAVE')"
        :is-loading="isSaving"
        sm
      />
    </form>
  </div>
</template>
