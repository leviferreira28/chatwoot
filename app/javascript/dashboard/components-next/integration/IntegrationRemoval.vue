<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// The end of an integration's page: remove it, erasing what was saved, after a confirmation
// that says what stops working. To only stop it for a while, the page's "Ativo" switch keeps
// everything saved. History (contracts, notes, transcriptions) is never erased.
const props = defineProps({
  // What stops working, shown in the confirmation
  impact: { type: String, required: true },
  // Why it can't be removed now (empty: it can)
  blockedReason: { type: String, default: '' },
  remove: { type: Function, required: true },
});
const emit = defineEmits(['removed']);

const { t } = useI18n();

const dialogRef = ref(null);
const isRemoving = ref(false);

const confirm = async () => {
  isRemoving.value = true;
  try {
    await props.remove();
    dialogRef.value.close();
    useAlert(t('INTEGRATION_REMOVAL.DONE'));
    emit('removed');
  } catch (error) {
    useAlert(
      error?.response?.data?.error ||
        error?.response?.data?.message ||
        t('INTEGRATION_REMOVAL.ERROR')
    );
  } finally {
    isRemoving.value = false;
  }
};
</script>

<template>
  <section
    class="flex flex-col gap-3 p-4 mt-2 rounded-xl outline outline-1 outline-n-ruby-6"
  >
    <div class="flex flex-col gap-1">
      <span class="text-heading-3 text-n-slate-12">
        {{ $t('INTEGRATION_REMOVAL.TITLE') }}
      </span>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('INTEGRATION_REMOVAL.HINT') }}
      </p>
      <p v-if="blockedReason" class="mb-0 text-label-small text-n-amber-11">
        {{ blockedReason }}
      </p>
    </div>
    <div>
      <Button
        type="button"
        :label="$t('INTEGRATION_REMOVAL.BUTTON')"
        icon="i-lucide-trash-2"
        ruby
        faded
        sm
        :disabled="!!blockedReason"
        @click="dialogRef.open()"
      />
    </div>

    <Dialog
      ref="dialogRef"
      type="alert"
      :title="$t('INTEGRATION_REMOVAL.CONFIRM_TITLE')"
      :description="impact"
      :confirm-button-label="$t('INTEGRATION_REMOVAL.CONFIRM')"
      :is-loading="isRemoving"
      @confirm="confirm"
    >
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('INTEGRATION_REMOVAL.KEEPS') }}
      </p>
    </Dialog>
  </section>
</template>
