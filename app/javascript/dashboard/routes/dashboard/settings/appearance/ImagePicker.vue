<script setup>
import { computed, onBeforeUnmount, ref } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';

const props = defineProps({
  label: {
    type: String,
    required: true,
  },
  hint: {
    type: String,
    default: '',
  },
  currentUrl: {
    type: String,
    default: '',
  },
  // Square previews for icons, wide ones for logos
  square: {
    type: Boolean,
    default: false,
  },
  darkPreview: {
    type: Boolean,
    default: false,
  },
});

const file = defineModel('file', { type: Object, default: null });
const removed = defineModel('removed', { type: Boolean, default: false });

const ACCEPTED_TYPES = 'image/png,image/jpeg,image/webp';

const inputRef = ref(null);
const objectUrl = ref('');

const previewUrl = computed(() => {
  if (objectUrl.value) return objectUrl.value;
  return removed.value ? '' : props.currentUrl;
});

const revokePreview = () => {
  if (objectUrl.value) URL.revokeObjectURL(objectUrl.value);
  objectUrl.value = '';
};

const pickFile = event => {
  const [selected] = event.target.files;
  event.target.value = '';
  if (!selected) return;
  revokePreview();
  objectUrl.value = URL.createObjectURL(selected);
  file.value = selected;
  removed.value = false;
};

const remove = () => {
  revokePreview();
  file.value = null;
  removed.value = true;
};

onBeforeUnmount(revokePreview);
</script>

<template>
  <div class="flex flex-col gap-2">
    <span class="text-label-small text-n-slate-12">{{ label }}</span>
    <div
      class="grid place-content-center rounded-lg outline outline-1 -outline-offset-1 outline-n-weak overflow-hidden"
      :class="[
        square ? 'size-20' : 'h-20 w-48',
        darkPreview ? 'bg-n-slate-12' : 'bg-n-alpha-1',
      ]"
    >
      <img
        v-if="previewUrl"
        :src="previewUrl"
        :alt="label"
        class="max-h-16 max-w-full object-contain"
      />
      <span v-else class="i-lucide-image size-6 text-n-slate-9" />
    </div>
    <div class="flex gap-2">
      <Button
        :label="$t('APPEARANCE.CHOOSE_IMAGE')"
        icon="i-lucide-upload"
        slate
        faded
        xs
        @click="inputRef.click()"
      />
      <Button
        v-if="previewUrl"
        :label="$t('APPEARANCE.REMOVE_IMAGE')"
        ruby
        faded
        xs
        @click="remove"
      />
    </div>
    <span v-if="hint" class="text-label-small text-n-slate-11">{{ hint }}</span>
    <input
      ref="inputRef"
      type="file"
      class="hidden"
      :accept="ACCEPTED_TYPES"
      @change="pickFile"
    />
  </div>
</template>
