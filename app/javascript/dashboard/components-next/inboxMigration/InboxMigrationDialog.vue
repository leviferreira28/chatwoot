<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import InboxMigrationAPI from 'dashboard/api/inboxMigration';
import { migrationTargets } from 'dashboard/helper/inboxMigration';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// "Transferir atendimentos", like ZPRO's, but only to another inbox of the same WhatsApp
// number. A whole channel (its open and pending conversations, in the background) or the
// selected conversations; each one goes with its whole history.
const emit = defineEmits(['migrated']);

const { t } = useI18n();
const inboxes = useMapGetter('inboxes/getInboxes');

const dialogRef = ref(null);
const sourceInbox = ref(null);
const conversationIds = ref([]);
const sourceInboxIds = ref([]);
const targetId = ref(null);
const isSaving = ref(false);

const isChannelMode = computed(() => !!sourceInbox.value);
const targets = computed(() =>
  migrationTargets(inboxes.value, sourceInboxIds.value)
);
const description = computed(() =>
  isChannelMode.value
    ? t('INBOX_MIGRATION.CHANNEL_TEXT', { name: sourceInbox.value.name })
    : t('INBOX_MIGRATION.SELECTION_TEXT', {
        count: conversationIds.value.length,
      })
);

const open = ({ inbox = null, ids = [], inboxIds = [] }) => {
  sourceInbox.value = inbox;
  conversationIds.value = ids;
  sourceInboxIds.value = inbox ? [inbox.id] : [...new Set(inboxIds)];
  targetId.value = targets.value.length === 1 ? targets.value[0].id : null;
  dialogRef.value.open();
};

const moveChannel = async () => {
  const { data } = await InboxMigrationAPI.moveInbox(
    sourceInbox.value.id,
    targetId.value
  );
  useAlert(t('INBOX_MIGRATION.CHANNEL_DONE', { count: data.count }));
};

const moveSelection = async () => {
  const { data } = await InboxMigrationAPI.moveConversations(
    conversationIds.value,
    targetId.value
  );
  useAlert(
    data.skipped
      ? t('INBOX_MIGRATION.SELECTION_DONE_SKIPPED', data)
      : t('INBOX_MIGRATION.SELECTION_DONE', data)
  );
};

const migrate = async () => {
  isSaving.value = true;
  try {
    await (isChannelMode.value ? moveChannel() : moveSelection());
    dialogRef.value.close();
    emit('migrated');
  } catch (error) {
    useAlert(error?.response?.data?.error || t('INBOX_MIGRATION.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('INBOX_MIGRATION.TITLE')"
    :description="description"
    :confirm-button-label="$t('INBOX_MIGRATION.CONFIRM')"
    :disable-confirm-button="!targetId"
    :is-loading="isSaving"
    width="md"
    @confirm="migrate"
  >
    <div class="flex flex-col gap-3">
      <p v-if="!targets.length" class="mb-0 text-body-main text-n-ruby-11">
        {{ $t('INBOX_MIGRATION.NO_TARGET') }}
      </p>
      <template v-else>
        <select v-model="targetId" class="!mb-0">
          <option :value="null" disabled>
            {{ $t('INBOX_MIGRATION.PICK') }}
          </option>
          <option v-for="inbox in targets" :key="inbox.id" :value="inbox.id">
            {{ inbox.name }}
          </option>
        </select>
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('INBOX_MIGRATION.HINT') }}
        </p>
      </template>
    </div>
  </Dialog>
</template>
