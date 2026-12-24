<script setup>
import { computed, ref, watch } from 'vue';
import SignaturePad from './SignaturePad.vue';
import { SIGNATURE_FONTS, SIGNATURE_INK } from '../constants';

// The signature, drawn or typed (whichever the contract allows; tabs when both). A typed name
// is also drawn in the chosen handwriting font, so the report shows it as a signature.
// Emits ready (whether there is a signature) and exposes capture(): { signature, typed_name }.
const props = defineProps({
  allowDraw: { type: Boolean, default: true },
  allowType: { type: Boolean, default: true },
  signerName: { type: String, default: '' },
});
const emit = defineEmits(['ready']);

const TYPED_WIDTH = 900;
const TYPED_HEIGHT = 260;
const TYPED_FONT_SIZE = 110;

const kinds = computed(() =>
  [props.allowDraw && 'draw', props.allowType && 'type'].filter(Boolean)
);
const kind = ref(kinds.value[0]);
const drawing = ref('');
const typedName = ref(props.signerName);
const font = ref(SIGNATURE_FONTS[0]);

const ready = computed(() =>
  kind.value === 'draw'
    ? Boolean(drawing.value)
    : Boolean(typedName.value.trim())
);
watch(ready, value => emit('ready', value), { immediate: true });

const typedPicture = async () => {
  await document.fonts.load(`${TYPED_FONT_SIZE}px "${font.value.family}"`);
  const canvas = document.createElement('canvas');
  canvas.width = TYPED_WIDTH;
  canvas.height = TYPED_HEIGHT;
  const context = canvas.getContext('2d');
  context.fillStyle = SIGNATURE_INK;
  context.textAlign = 'center';
  context.textBaseline = 'middle';
  let size = TYPED_FONT_SIZE;
  context.font = `${size}px "${font.value.family}"`;
  while (context.measureText(typedName.value).width > TYPED_WIDTH - 40) {
    size -= 6;
    context.font = `${size}px "${font.value.family}"`;
  }
  context.fillText(typedName.value.trim(), TYPED_WIDTH / 2, TYPED_HEIGHT / 2);
  return canvas.toDataURL('image/png');
};

const capture = async () =>
  kind.value === 'draw'
    ? { signature: drawing.value }
    : { signature: await typedPicture(), typed_name: typedName.value.trim() };

defineExpose({ capture });
</script>

<template>
  <div class="flex flex-col gap-4">
    <div
      v-if="kinds.length > 1"
      class="grid grid-cols-2 border-b border-n-weak"
      role="tablist"
    >
      <button
        v-for="option in kinds"
        :key="option"
        type="button"
        role="tab"
        :aria-selected="kind === option"
        class="flex items-center justify-center gap-2 py-3 -mb-px text-body-main border-b-2"
        :class="
          kind === option
            ? 'border-kzsign text-kzsign dark:border-kzsign-dark dark:text-kzsign-dark font-medium'
            : 'border-transparent text-n-slate-11'
        "
        @click="kind = option"
      >
        <span
          :class="option === 'draw' ? 'i-lucide-pen-line' : 'i-lucide-type'"
          class="size-5"
        />
        {{ option === 'draw' ? $t('SIGNATURE.DRAW') : $t('SIGNATURE.TYPE') }}
      </button>
    </div>

    <SignaturePad v-if="kind === 'draw'" @change="drawing = $event" />

    <div v-else class="flex flex-col gap-4">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('SIGNATURE.TYPED_LABEL') }}
        <input
          v-model="typedName"
          type="text"
          maxlength="120"
          autocomplete="name"
          class="w-full px-4 py-3 rounded-xl text-body-main bg-n-alpha-1 text-n-slate-12 outline outline-1 outline-n-weak focus:outline-kzsign"
        />
      </label>
      <span class="text-label-small text-n-slate-11">
        {{ $t('SIGNATURE.FONT') }}
      </span>
      <div class="grid gap-2">
        <button
          v-for="option in SIGNATURE_FONTS"
          :key="option.key"
          type="button"
          class="flex items-center justify-center h-20 px-3 overflow-hidden rounded-xl bg-white text-[#0F172A] outline"
          :class="
            font.key === option.key
              ? 'outline-2 outline-kzsign'
              : 'outline-1 outline-n-weak'
          "
          @click="font = option"
        >
          <span class="text-4xl truncate" :class="option.className">
            {{ typedName.trim() || signerName }}
          </span>
        </button>
      </div>
    </div>
  </div>
</template>
