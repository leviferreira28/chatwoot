<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import InboxArchiveAPI from 'dashboard/api/inboxArchive';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "Arquivar caixa" at the end of the inbox settings (administrators): the inbox leaves use
// and the lists, its conversations and reports stay; "Restaurar" brings it back inactive
// (Inboxes::ArchiveService). Deleting for good is done on the server, with a backup first.
const props = defineProps({
  inbox: { type: Object, required: true },
});

const { t } = useI18n();
const store = useStore();
const router = useRouter();

const dialogRef = ref(null);
const isSaving = ref(false);

const save = async archived => {
  isSaving.value = true;
  try {
    await InboxArchiveAPI.update(props.inbox.id, archived);
    await store.dispatch('inboxes/get');
    useAlert(
      archived ? t('INBOX_ARCHIVE.ARCHIVED') : t('INBOX_ARCHIVE.RESTORED')
    );
    if (archived) {
      dialogRef.value.close();
      router.push({ name: 'channel_sessions_index' });
    }
  } catch (error) {
    useAlert(error?.response?.data?.error || t('INBOX_ARCHIVE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-2 p-4 mt-6 rounded-xl outline outline-1 outline-n-amber-6"
  >
    <span class="text-heading-3 text-n-slate-12">
      {{ $t('INBOX_ARCHIVE.TITLE') }}
    </span>
    <p class="mb-0 text-body-main text-n-slate-11">
      {{
        inbox.archived_at
          ? $t('INBOX_ARCHIVE.IS_ARCHIVED')
          : $t('INBOX_ARCHIVE.DESCRIPTION')
      }}
    </p>
    <div>
      <Button
        v-if="inbox.archived_at"
        type="button"
        :label="$t('INBOX_ARCHIVE.RESTORE')"
        icon="i-lucide-archive-restore"
        sm
        :is-loading="isSaving"
        @click="save(false)"
      />
      <Button
        v-else
        type="button"
        :label="$t('INBOX_ARCHIVE.BUTTON')"
        icon="i-lucide-archive"
        amber
        sm
        @click="dialogRef.open()"
      />
    </div>
    <Dialog
      ref="dialogRef"
      type="alert"
      :title="$t('INBOX_ARCHIVE.CONFIRM_TITLE', { name: inbox.name })"
      :confirm-button-label="$t('INBOX_ARCHIVE.CONFIRM')"
      :is-loading="isSaving"
      @confirm="save(true)"
    >
      <ul class="flex flex-col gap-1 mb-0 ps-4 list-disc text-body-main">
        <li>{{ $t('INBOX_ARCHIVE.WARN_USE') }}</li>
        <li>{{ $t('INBOX_ARCHIVE.WARN_KEEP') }}</li>
        <li v-if="inbox.whatsapp_qr_provider">
          {{ $t('INBOX_ARCHIVE.WARN_SESSION') }}
        </li>
        <li v-if="inbox.hybrid_transport">
          {{ $t('INBOX_ARCHIVE.WARN_TRANSPORT') }}
        </li>
        <li>{{ $t('INBOX_ARCHIVE.WARN_AI') }}</li>
        <li v-if="!inbox.whatsapp_qr_provider">
          {{ $t('INBOX_ARCHIVE.WARN_PROVIDER') }}
        </li>
      </ul>
    </Dialog>
  </div>
</template>
