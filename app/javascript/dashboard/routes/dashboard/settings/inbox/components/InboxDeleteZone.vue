<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "Zona de perigo" of an inbox (administrators): deleting it removes its conversations and
// messages for good, its WhatsApp session (unofficial) and its AI agent link; a hybrid
// transport also takes the official inbox back to sending on its own. The name is typed to
// confirm. Pausing (Canais) keeps the history instead.
const props = defineProps({
  inbox: { type: Object, required: true },
});

const { t } = useI18n();
const store = useStore();
const router = useRouter();

const dialogRef = ref(null);
const typedName = ref('');
const isDeleting = ref(false);

const nameMatches = computed(
  () => typedName.value.trim() === (props.inbox.name || '').trim()
);

const open = () => {
  typedName.value = '';
  dialogRef.value.open();
};

const remove = async () => {
  if (!nameMatches.value) return;
  isDeleting.value = true;
  try {
    await store.dispatch('inboxes/delete', props.inbox.id);
    useAlert(t('INBOX_DELETE_ZONE.SUCCESS'));
    dialogRef.value.close();
    router.push({ name: 'channel_sessions_index' });
  } catch (error) {
    useAlert(error?.message || t('INBOX_DELETE_ZONE.ERROR'));
  } finally {
    isDeleting.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-2 p-4 mt-6 rounded-xl outline outline-1 outline-n-ruby-6"
  >
    <span class="text-heading-3 text-n-ruby-11">
      {{ $t('INBOX_DELETE_ZONE.TITLE') }}
    </span>
    <p class="mb-0 text-body-main text-n-slate-11">
      {{ $t('INBOX_DELETE_ZONE.DESCRIPTION') }}
    </p>
    <div>
      <Button
        type="button"
        :label="$t('INBOX_DELETE_ZONE.BUTTON')"
        icon="i-lucide-trash-2"
        ruby
        sm
        @click="open"
      />
    </div>
    <Dialog
      ref="dialogRef"
      type="alert"
      :title="$t('INBOX_DELETE_ZONE.CONFIRM_TITLE', { name: inbox.name })"
      :confirm-button-label="$t('INBOX_DELETE_ZONE.CONFIRM')"
      :disable-confirm-button="!nameMatches || isDeleting"
      :is-loading="isDeleting"
      @confirm="remove"
    >
      <ul class="flex flex-col gap-1 mb-0 ps-4 list-disc text-body-main">
        <li>{{ $t('INBOX_DELETE_ZONE.WARN_HISTORY') }}</li>
        <li v-if="inbox.whatsapp_qr_provider">
          {{ $t('INBOX_DELETE_ZONE.WARN_SESSION') }}
        </li>
        <li v-if="inbox.hybrid_transport">
          {{ $t('INBOX_DELETE_ZONE.WARN_TRANSPORT') }}
        </li>
        <li>{{ $t('INBOX_DELETE_ZONE.WARN_PAUSE') }}</li>
      </ul>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('INBOX_DELETE_ZONE.TYPE_NAME', { name: inbox.name }) }}
        <input v-model="typedName" type="text" class="!mb-0" />
      </label>
    </Dialog>
  </div>
</template>
