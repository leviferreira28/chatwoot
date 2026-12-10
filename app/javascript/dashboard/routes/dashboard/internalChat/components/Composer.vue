<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';

const emit = defineEmits(['send', 'typing']);

const TYPING_PING_MS = 3000;

const { t } = useI18n();

const content = ref('');
const files = ref([]);
const ticketNumber = ref('');
const isTicketOpen = ref(false);
const isSending = ref(false);
const fileInput = ref(null);
let lastTypingPing = 0;

const reset = () => {
  content.value = '';
  files.value = [];
  ticketNumber.value = '';
  isTicketOpen.value = false;
};

const onInput = () => {
  const now = Date.now();
  if (now - lastTypingPing > TYPING_PING_MS) {
    lastTypingPing = now;
    emit('typing', true);
  }
};

const onFilesPicked = event => {
  files.value = [...files.value, ...event.target.files];
  event.target.value = '';
};

const removeFile = index => {
  files.value = files.value.filter((_, position) => position !== index);
};

const send = async () => {
  const sharedConversationId = ticketNumber.value.replace(/\D/g, '');
  if (!content.value.trim() && !files.value.length && !sharedConversationId) {
    return;
  }
  isSending.value = true;
  try {
    await new Promise((resolve, reject) => {
      emit('send', {
        payload: {
          content: content.value.trim(),
          files: files.value,
          sharedConversationId,
        },
        resolve,
        reject,
      });
    });
    lastTypingPing = 0;
    emit('typing', false);
    reset();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('INTERNAL_CHAT.SEND_ERROR'));
  } finally {
    isSending.value = false;
  }
};

const onKeydown = event => {
  if (event.key === 'Enter' && !event.shiftKey) {
    event.preventDefault();
    send();
  }
};
</script>

<template>
  <div class="flex flex-col gap-2 p-3 border-t border-n-weak">
    <div v-if="files.length" class="flex flex-wrap gap-2">
      <span
        v-for="(file, index) in files"
        :key="`${file.name}-${index}`"
        class="flex items-center gap-1 px-2 py-1 rounded-md bg-n-alpha-2 text-label-small text-n-slate-12"
      >
        <span class="i-lucide-paperclip size-3.5" />
        <span class="max-w-40 truncate">{{ file.name }}</span>
        <button
          type="button"
          class="i-lucide-x size-3.5"
          :aria-label="$t('INTERNAL_CHAT.REMOVE')"
          @click="removeFile(index)"
        />
      </span>
    </div>
    <input
      v-if="isTicketOpen"
      v-model="ticketNumber"
      type="text"
      inputmode="numeric"
      class="!mb-0 w-full max-w-48"
      :placeholder="$t('INTERNAL_CHAT.SHARE_TICKET_PLACEHOLDER')"
    />
    <div class="flex items-end gap-2">
      <div
        class="flex items-end flex-1 min-w-0 gap-0.5 px-1 py-1 rounded-2xl bg-n-alpha-1 outline outline-1 -outline-offset-1 outline-n-weak focus-within:outline-n-brand"
      >
        <Button
          v-tooltip.top="$t('INTERNAL_CHAT.ATTACH')"
          icon="i-lucide-paperclip"
          slate
          ghost
          xs
          class="flex-shrink-0"
          @click="fileInput.click()"
        />
        <Button
          v-tooltip.top="$t('INTERNAL_CHAT.SHARE_TICKET')"
          icon="i-lucide-message-square-share"
          slate
          ghost
          xs
          class="flex-shrink-0"
          @click="isTicketOpen = !isTicketOpen"
        />
        <input
          ref="fileInput"
          type="file"
          multiple
          class="hidden"
          @change="onFilesPicked"
        />
        <textarea
          v-model="content"
          v-tooltip.top="$t('INTERNAL_CHAT.ENTER_HINT')"
          rows="1"
          class="!mb-0 !py-1 !px-1 !min-h-0 flex-1 min-w-0 max-h-32 resize-none !border-0 !bg-transparent !shadow-none !outline-none text-sm [field-sizing:content]"
          :placeholder="$t('INTERNAL_CHAT.PLACEHOLDER')"
          @input="onInput"
          @keydown="onKeydown"
        />
      </div>
      <Button
        v-tooltip.top="$t('INTERNAL_CHAT.SEND')"
        icon="i-lucide-send"
        :is-loading="isSending"
        sm
        class="flex-shrink-0 !rounded-full"
        :aria-label="$t('INTERNAL_CHAT.SEND')"
        @click="send"
      />
    </div>
  </div>
</template>
