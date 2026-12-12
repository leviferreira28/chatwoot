<script setup>
import {
  computed,
  defineAsyncComponent,
  nextTick,
  onBeforeUnmount,
  ref,
  watch,
} from 'vue';
import { useI18n } from 'vue-i18n';
import { vOnClickOutside } from '@vueuse/components';
import { useAlert } from 'dashboard/composables';
import { mentionQuery } from 'dashboard/helper/internalChatMessages';
import Button from 'dashboard/components-next/button/Button.vue';

// Message box of the internal chat: text with emoji and @mentions, files (picked, pasted or
// dropped), a recorded audio, a shared conversation, and the bar of the message being
// answered or edited
const props = defineProps({
  // Colleagues who can be @mentioned: { id, name }
  members: { type: Array, default: () => [] },
  replyingTo: { type: Object, default: null },
  editing: { type: Object, default: null },
});

const emit = defineEmits([
  'send',
  'typing',
  'saveEdit',
  'cancelReply',
  'cancelEdit',
]);

const EmojiPicker = defineAsyncComponent(
  () => import('shared/components/emoji/EmojiPicker.vue')
);

const TYPING_PING_MS = 3000;
const MAX_MENTION_OPTIONS = 6;
const SECOND_MS = 1000;

const { t } = useI18n();

const content = ref('');
const files = ref([]);
const ticketNumber = ref('');
const isTicketOpen = ref(false);
const isSending = ref(false);
const isEmojiOpen = ref(false);
const isDragging = ref(false);
const fileInput = ref(null);
const textareaRef = ref(null);
const mentioned = ref([]);
const mention = ref(null);
const mentionIndex = ref(0);
const recorder = ref(null);
const recordingSeconds = ref(0);
let recordedChunks = [];
let recordingTimer = null;
let lastTypingPing = 0;

const mentionOptions = computed(() => {
  if (mention.value === null) return [];
  const query = mention.value.toLowerCase();
  return props.members
    .filter(member => member.name.toLowerCase().includes(query))
    .slice(0, MAX_MENTION_OPTIONS);
});

const recordingTime = computed(() => {
  const minutes = Math.floor(recordingSeconds.value / 60);
  const seconds = String(recordingSeconds.value % 60).padStart(2, '0');
  return `${minutes}:${seconds}`;
});

const focus = () => nextTick(() => textareaRef.value?.focus());

const reset = () => {
  content.value = '';
  files.value = [];
  mentioned.value = [];
  ticketNumber.value = '';
  isTicketOpen.value = false;
};

watch(
  () => props.editing,
  message => {
    content.value = message ? message.content || '' : '';
    if (message) focus();
  }
);
watch(
  () => props.replyingTo,
  message => message && focus()
);

const updateMention = () => {
  const textarea = textareaRef.value;
  mention.value = textarea
    ? mentionQuery(content.value, textarea.selectionStart)
    : null;
  mentionIndex.value = 0;
};

const onInput = () => {
  updateMention();
  if (props.editing) return;
  const now = Date.now();
  if (now - lastTypingPing > TYPING_PING_MS) {
    lastTypingPing = now;
    emit('typing', true);
  }
};

const pickMention = member => {
  const textarea = textareaRef.value;
  const cursor = textarea.selectionStart;
  const before = content.value.slice(0, cursor).replace(/@[\p{L}\d_]*$/u, '');
  content.value = `${before}@${member.name} ${content.value.slice(cursor)}`;
  if (!mentioned.value.some(item => item.id === member.id)) {
    mentioned.value = [...mentioned.value, member];
  }
  mention.value = null;
  focus();
};

const insertEmoji = ({ emoji }) => {
  const textarea = textareaRef.value;
  const cursor = textarea?.selectionStart ?? content.value.length;
  content.value = `${content.value.slice(0, cursor)}${emoji}${content.value.slice(cursor)}`;
  isEmojiOpen.value = false;
  focus();
};

const addFiles = list => {
  files.value = [...files.value, ...list];
};

const onFilesPicked = event => {
  addFiles(event.target.files);
  event.target.value = '';
};

// Ctrl+V of a print or a copied image attaches it
const onPaste = event => {
  const pasted = [...(event.clipboardData?.files || [])];
  if (!pasted.length) return;
  event.preventDefault();
  addFiles(pasted);
};

const onDrop = event => {
  isDragging.value = false;
  addFiles(event.dataTransfer?.files || []);
};

const removeFile = index => {
  files.value = files.value.filter((_, position) => position !== index);
};

// Only the mentions still written in the text notify
const mentionedUserIds = () =>
  mentioned.value
    .filter(member => content.value.includes(`@${member.name}`))
    .map(member => member.id);

const submit = async payload => {
  isSending.value = true;
  try {
    await new Promise((resolve, reject) => {
      emit('send', { payload, resolve, reject });
    });
    lastTypingPing = 0;
    emit('typing', false);
    reset();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('INTERNAL_CHAT.SEND_ERROR'));
  } finally {
    isSending.value = false;
  }
};

const send = () => {
  if (props.editing) {
    if (content.value.trim()) emit('saveEdit', content.value.trim());
    return;
  }
  const sharedConversationId = ticketNumber.value.replace(/\D/g, '');
  if (!content.value.trim() && !files.value.length && !sharedConversationId) {
    return;
  }
  submit({
    content: content.value.trim(),
    files: files.value,
    sharedConversationId,
    replyToId: props.replyingTo?.id,
    mentionedUserIds: mentionedUserIds(),
  });
};

const cancelBars = () => {
  if (props.editing) emit('cancelEdit');
  else if (props.replyingTo) emit('cancelReply');
};

const onKeydown = event => {
  if (mentionOptions.value.length) {
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault();
      const step = event.key === 'ArrowDown' ? 1 : -1;
      const count = mentionOptions.value.length;
      mentionIndex.value = (mentionIndex.value + step + count) % count;
      return;
    }
    if (event.key === 'Enter' || event.key === 'Tab') {
      event.preventDefault();
      pickMention(mentionOptions.value[mentionIndex.value]);
      return;
    }
  }
  if (event.key === 'Escape') cancelBars();
  if (event.key === 'Enter' && !event.shiftKey) {
    event.preventDefault();
    send();
  }
};

const stopTracks = () => {
  recorder.value?.stream.getTracks().forEach(track => track.stop());
  clearInterval(recordingTimer);
};

const startRecording = async () => {
  try {
    const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
    recordedChunks = [];
    recordingSeconds.value = 0;
    const mediaRecorder = new MediaRecorder(stream);
    mediaRecorder.ondataavailable = event => recordedChunks.push(event.data);
    mediaRecorder.start();
    recorder.value = mediaRecorder;
    recordingTimer = setInterval(() => {
      recordingSeconds.value += 1;
    }, SECOND_MS);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.MIC_ERROR'));
  }
};

const cancelRecording = () => {
  if (!recorder.value) return;
  recorder.value.onstop = null;
  recorder.value.stop();
  stopTracks();
  recorder.value = null;
};

const sendRecording = () => {
  const mediaRecorder = recorder.value;
  mediaRecorder.onstop = () => {
    const type = mediaRecorder.mimeType || 'audio/webm';
    const extension = type.includes('ogg') ? 'ogg' : 'webm';
    const audio = new File(recordedChunks, `audio-${Date.now()}.${extension}`, {
      type,
    });
    submit({ files: [audio], replyToId: props.replyingTo?.id });
  };
  mediaRecorder.stop();
  stopTracks();
  recorder.value = null;
};

onBeforeUnmount(cancelRecording);
</script>

<template>
  <div
    class="relative flex flex-col gap-2 p-3 border-t border-n-weak"
    @dragover.prevent="isDragging = true"
    @dragleave.self="isDragging = false"
    @drop.prevent="onDrop"
  >
    <div
      v-if="isDragging"
      class="absolute inset-1 z-20 grid place-content-center rounded-xl border-2 border-dashed border-n-brand bg-n-brand/10 text-label text-n-brand pointer-events-none"
    >
      {{ $t('INTERNAL_CHAT.DROP_HERE') }}
    </div>

    <div
      v-if="replyingTo || editing"
      class="flex items-center gap-2 px-3 py-1.5 rounded-lg border-s-4 border-n-brand bg-n-alpha-1"
    >
      <span
        :class="editing ? 'i-lucide-pencil' : 'i-lucide-reply'"
        class="size-4 flex-shrink-0 text-n-brand"
      />
      <div class="flex flex-col flex-1 min-w-0 text-label-small">
        <span class="font-medium text-n-slate-12">
          {{
            editing
              ? $t('INTERNAL_CHAT.EDITING')
              : $t('INTERNAL_CHAT.REPLYING_TO', {
                  name: replyingTo.sender?.name || '',
                })
          }}
        </span>
        <span class="truncate text-n-slate-11">
          {{
            (editing || replyingTo).content || $t('INTERNAL_CHAT.ATTACHMENT')
          }}
        </span>
      </div>
      <button
        type="button"
        class="i-lucide-x size-4 text-n-slate-11"
        :aria-label="$t('INTERNAL_CHAT.REMOVE')"
        @click="cancelBars"
      />
    </div>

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

    <ul
      v-if="mentionOptions.length"
      class="absolute bottom-full start-3 mb-1 z-30 w-64 p-1 rounded-xl bg-n-solid-1 shadow-lg outline outline-1 outline-n-weak"
    >
      <li v-for="(member, index) in mentionOptions" :key="member.id">
        <button
          type="button"
          class="w-full px-3 py-1.5 rounded-lg text-start text-body-main text-n-slate-12"
          :class="index === mentionIndex ? 'bg-n-alpha-2' : ''"
          @mousedown.prevent="pickMention(member)"
        >
          {{ `@${member.name}` }}
        </button>
      </li>
    </ul>

    <div v-if="recorder" class="flex items-center gap-2">
      <span class="size-2.5 rounded-full bg-n-ruby-9 animate-pulse" />
      <span class="flex-1 text-body-main text-n-slate-12 tabular-nums">
        {{ $t('INTERNAL_CHAT.RECORDING', { time: recordingTime }) }}
      </span>
      <Button
        v-tooltip.top="$t('INTERNAL_CHAT.CANCEL_RECORDING')"
        icon="i-lucide-trash-2"
        ruby
        ghost
        sm
        @click="cancelRecording"
      />
      <Button
        v-tooltip.top="$t('INTERNAL_CHAT.SEND')"
        icon="i-lucide-send"
        sm
        class="!rounded-full"
        :is-loading="isSending"
        @click="sendRecording"
      />
    </div>

    <div v-else class="flex items-end gap-2">
      <div
        class="relative flex items-end flex-1 min-w-0 gap-0.5 px-1 py-1 rounded-2xl bg-n-alpha-1 outline outline-1 -outline-offset-1 outline-n-weak focus-within:outline-n-brand"
      >
        <div v-on-click-outside="() => (isEmojiOpen = false)" class="relative">
          <Button
            v-tooltip.top="$t('INTERNAL_CHAT.EMOJI')"
            icon="i-lucide-smile"
            slate
            ghost
            xs
            class="flex-shrink-0"
            @click="isEmojiOpen = !isEmojiOpen"
          />
          <EmojiPicker
            v-if="isEmojiOpen"
            class="bottom-full mb-2 start-0"
            @select="insertEmoji"
          />
        </div>
        <template v-if="!editing">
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
        </template>
        <input
          ref="fileInput"
          type="file"
          multiple
          class="hidden"
          @change="onFilesPicked"
        />
        <textarea
          ref="textareaRef"
          v-model="content"
          v-tooltip.top="$t('INTERNAL_CHAT.ENTER_HINT')"
          rows="1"
          class="!mb-0 !py-1 !px-1 !min-h-0 flex-1 min-w-0 max-h-32 resize-none !border-0 !bg-transparent !shadow-none !outline-none text-sm [field-sizing:content]"
          :placeholder="$t('INTERNAL_CHAT.PLACEHOLDER')"
          @input="onInput"
          @click="updateMention"
          @keydown="onKeydown"
          @paste="onPaste"
        />
      </div>
      <Button
        v-if="!content.trim() && !files.length && !editing && !isTicketOpen"
        v-tooltip.top="$t('INTERNAL_CHAT.RECORD')"
        icon="i-lucide-mic"
        sm
        slate
        faded
        class="flex-shrink-0 !rounded-full"
        :aria-label="$t('INTERNAL_CHAT.RECORD')"
        @click="startRecording"
      />
      <Button
        v-else
        v-tooltip.top="
          editing ? $t('INTERNAL_CHAT.SAVE_EDIT') : $t('INTERNAL_CHAT.SEND')
        "
        :icon="editing ? 'i-lucide-check' : 'i-lucide-send'"
        :is-loading="isSending"
        sm
        class="flex-shrink-0 !rounded-full"
        :aria-label="$t('INTERNAL_CHAT.SEND')"
        @click="send"
      />
    </div>
  </div>
</template>
