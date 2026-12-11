<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Starts a conversation by typing a phone number, without creating the contact first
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

const digits = computed(() => phoneNumber.value.replace(/\D/g, ''));
const isReady = computed(() => inboxId.value && digits.value.length >= 10);

const open = () => {
  inboxId.value = inboxes.value[0]?.id || null;
  phoneNumber.value = '';
  name.value = '';
  startResolved.value = false;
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
    useAlert(
      error?.response?.data?.error || t('CONVERSATION_TOOLS.QUICK_START.ERROR')
    );
  } finally {
    isSaving.value = false;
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
          placeholder="+55 77 99999-9999"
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
    </div>
  </Dialog>
</template>
