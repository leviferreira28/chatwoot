<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Starts a conversation by typing a phone number, without creating the contact first.
// A number another agent is serving is not started: the dialog says who has it and
// offers to talk to them in the internal chat.
const { t } = useI18n();
const router = useRouter();
const inboxes = useMapGetter('inboxes/getInboxes');
const accountId = useMapGetter('getCurrentAccountId');

const dialogRef = ref(null);
const inboxId = ref(null);
const phoneNumber = ref('');
const name = ref('');
const startResolved = ref(false);
const isSaving = ref(false);
const taken = ref(null);
const { startDirect, openRoom, isWindowOpen } = useInternalChat();

watch(phoneNumber, () => {
  taken.value = null;
});

const digits = computed(() => phoneNumber.value.replace(/\D/g, ''));
const isReady = computed(() => inboxId.value && digits.value.length >= 10);

const open = () => {
  inboxId.value = inboxes.value[0]?.id || null;
  phoneNumber.value = '';
  name.value = '';
  startResolved.value = false;
  taken.value = null;
  dialogRef.value.open();
};

const start = async () => {
  isSaving.value = true;
  try {
    const { data } = await ConversationToolsAPI.quickStart({
      inboxId: inboxId.value,
      phoneNumber: `+${digits.value}`,
      name: name.value.trim(),
      resolved: startResolved.value,
    });
    dialogRef.value.close();
    router.push(
      frontendURL(conversationUrl({ accountId: accountId.value, id: data.id }))
    );
  } catch (error) {
    if (error?.response?.status === 409) {
      taken.value = error.response.data;
      return;
    }
    useAlert(
      error?.response?.data?.error || t('CONVERSATION_TOOLS.QUICK_START.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

const talkToAgent = async () => {
  try {
    const room = await startDirect(taken.value.assignee.id);
    dialogRef.value.close();
    isWindowOpen.value = true;
    openRoom(room.id);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.CREATE_ERROR'));
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.QUICK_START.TITLE')"
    :description="$t('CONVERSATION_TOOLS.QUICK_START.DESCRIPTION')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.QUICK_START.CONFIRM')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="md"
    @confirm="start"
  >
    <div class="flex flex-col gap-3">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_TOOLS.QUICK_START.INBOX') }}
        <select v-model="inboxId" class="!mb-0">
          <option v-for="inbox in inboxes" :key="inbox.id" :value="inbox.id">
            {{ inbox.name }}
          </option>
        </select>
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_TOOLS.QUICK_START.PHONE') }}
        <input
          v-model="phoneNumber"
          type="tel"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.QUICK_START.PHONE_PLACEHOLDER')"
        />
      </label>
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_TOOLS.QUICK_START.NAME') }}
        <input v-model="name" class="!mb-0" />
      </label>
      <label class="flex items-start gap-2 text-label-small text-n-slate-12">
        <input v-model="startResolved" type="checkbox" class="!mb-0 mt-0.5" />
        <span class="flex flex-col">
          {{ $t('CONVERSATION_TOOLS.QUICK_START.RESOLVED') }}
          <span class="text-n-slate-11">
            {{ $t('CONVERSATION_TOOLS.QUICK_START.RESOLVED_HINT') }}
          </span>
        </span>
      </label>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_TOOLS.QUICK_START.HINT') }}
      </p>
      <div
        v-if="taken"
        class="flex flex-col gap-2 p-3 rounded-lg bg-n-amber-9/10 text-n-amber-12"
      >
        <p class="flex items-start gap-2 mb-0 text-body-main">
          <span class="i-lucide-user-check size-4 mt-0.5 shrink-0" />
          {{ taken.error }}
        </p>
        <Button
          :label="
            $t('CONVERSATION_TOOLS.QUICK_START.TALK_TO_AGENT', {
              name: taken.assignee.name,
            })
          "
          icon="i-ph-chats-circle-duotone"
          amber
          faded
          sm
          class="self-start"
          @click="talkToAgent"
        />
      </div>
    </div>
  </Dialog>
</template>
