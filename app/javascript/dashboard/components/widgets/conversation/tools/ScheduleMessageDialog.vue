<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// A message that goes out by itself at the chosen time, and the ones already scheduled
const { t } = useI18n();

const dialogRef = ref(null);
const conversationId = ref(null);
const content = ref('');
const sendAt = ref('');
const scheduled = ref([]);
const isSaving = ref(false);

const pad = value => String(value).padStart(2, '0');
const toLocalInput = date =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
const formatDate = value =>
  new Date(value).toLocaleString([], {
    dateStyle: 'short',
    timeStyle: 'short',
  });

const pending = computed(() =>
  scheduled.value.filter(item => item.status === 'pending')
);
const isReady = computed(
  () => content.value.trim() && sendAt.value && new Date(sendAt.value) > new Date()
);

const load = async () => {
  const { data } = await ConversationToolsAPI.scheduledMessages(
    conversationId.value
  );
  scheduled.value = data;
};

const open = chat => {
  conversationId.value = chat.id;
  content.value = '';
  sendAt.value = toLocalInput(new Date(Date.now() + 60 * 60 * 1000));
  scheduled.value = [];
  dialogRef.value.open();
  load();
};

const schedule = async () => {
  isSaving.value = true;
  try {
    await ConversationToolsAPI.scheduleMessage(conversationId.value, {
      content: content.value.trim(),
      sendAt: new Date(sendAt.value).toISOString(),
    });
    useAlert(t('CONVERSATION_TOOLS.SCHEDULE.DONE'));
    content.value = '';
    load();
  } catch (error) {
    useAlert(t('CONVERSATION_TOOLS.SCHEDULE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const cancel = async item => {
  await ConversationToolsAPI.cancelScheduledMessage(conversationId.value, item.id);
  load();
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.SCHEDULE.TITLE')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.SCHEDULE.CONFIRM')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="md"
    @confirm="schedule"
  >
    <div class="flex flex-col gap-3">
      <textarea
        v-model="content"
        rows="4"
        class="!mb-0"
        :placeholder="$t('CONVERSATION_TOOLS.SCHEDULE.PLACEHOLDER')"
      />
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_TOOLS.SCHEDULE.SEND_AT') }}
        <input v-model="sendAt" type="datetime-local" class="!mb-0" />
      </label>
      <div v-if="pending.length" class="flex flex-col gap-2">
        <span class="text-label-small text-n-slate-11">
          {{ $t('CONVERSATION_TOOLS.SCHEDULE.PENDING') }}
        </span>
        <div
          v-for="item in pending"
          :key="item.id"
          class="flex items-start gap-2 p-2 rounded-lg bg-n-alpha-1"
        >
          <div class="flex flex-col flex-1 min-w-0">
            <span class="text-xs text-n-slate-11">
              {{
                $t('CONVERSATION_TOOLS.SCHEDULE.ITEM', {
                  date: formatDate(item.send_at),
                  name: item.user.name,
                })
              }}
            </span>
            <span class="text-sm text-n-slate-12 break-words line-clamp-3">
              {{ item.content }}
            </span>
          </div>
          <Button
            size="xs"
            variant="ghost"
            color="ruby"
            icon="i-lucide-trash-2"
            :title="$t('CONVERSATION_TOOLS.SCHEDULE.CANCEL')"
            @click="cancel(item)"
          />
        </div>
      </div>
    </div>
  </Dialog>
</template>
