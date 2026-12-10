<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { onClickOutside } from '@vueuse/core';
import { useSoundMode } from 'dashboard/composables/useSoundMode';
import { SOUND_MODES } from 'dashboard/helper/soundMode';

// Top bar button to choose which notifications ring, like ZPRO's
const { t } = useI18n();
const { mode, setMode } = useSoundMode();

const menuRef = ref(null);
const isOpen = ref(false);
onClickOutside(menuRef, () => {
  isOpen.value = false;
});

const options = computed(() => [
  {
    value: SOUND_MODES.ALL,
    title: t('SOUND_MODE.OPTIONS.ALL.TITLE'),
    description: t('SOUND_MODE.OPTIONS.ALL.DESCRIPTION'),
  },
  {
    value: SOUND_MODES.QUIET_GROUPS,
    title: t('SOUND_MODE.OPTIONS.QUIET_GROUPS.TITLE'),
    description: t('SOUND_MODE.OPTIONS.QUIET_GROUPS.DESCRIPTION'),
  },
  {
    value: SOUND_MODES.NO_INTERNAL_CHAT,
    title: t('SOUND_MODE.OPTIONS.NO_INTERNAL_CHAT.TITLE'),
    description: t('SOUND_MODE.OPTIONS.NO_INTERNAL_CHAT.DESCRIPTION'),
  },
  {
    value: SOUND_MODES.NONE,
    title: t('SOUND_MODE.OPTIONS.NONE.TITLE'),
    description: t('SOUND_MODE.OPTIONS.NONE.DESCRIPTION'),
  },
]);
const isMuted = computed(() => mode.value !== SOUND_MODES.ALL);
const buttonLabel = computed(
  () =>
    `${t('SOUND_MODE.TITLE')}: ${options.value.find(option => option.value === mode.value)?.title}`
);

const choose = value => {
  setMode(value);
  isOpen.value = false;
};
</script>

<template>
  <div ref="menuRef" class="relative">
    <button
      v-tooltip.bottom="buttonLabel"
      type="button"
      class="relative grid place-content-center h-8 w-9 rounded-xl transition-colors"
      :class="
        isMuted
          ? 'text-n-amber-11 bg-n-amber-9/10 hover:bg-n-amber-9/20'
          : 'text-n-slate-11 bg-n-alpha-1 hover:bg-n-alpha-2'
      "
      :aria-label="buttonLabel"
      :aria-expanded="isOpen"
      @click="isOpen = !isOpen"
    >
      <span
        class="size-[1.125rem]"
        :class="
          mode === SOUND_MODES.NONE
            ? 'i-ph-speaker-x-duotone'
            : 'i-ph-speaker-high-duotone'
        "
      />
      <span
        v-if="isMuted"
        class="absolute top-1 end-1 size-1.5 rounded-full bg-n-amber-9"
      />
    </button>
    <div
      v-if="isOpen"
      class="absolute z-50 end-0 top-10 w-80 rounded-xl shadow-lg bg-n-solid-2 outline outline-1 outline-n-weak"
    >
      <div class="px-4 pt-3 pb-2 border-b border-n-weak">
        <p class="mb-0.5 text-sm font-semibold text-n-slate-12">
          {{ $t('SOUND_MODE.TITLE') }}
        </p>
        <p class="mb-0 text-xs text-n-slate-11">
          {{ $t('SOUND_MODE.DESCRIPTION') }}
        </p>
      </div>
      <div class="flex flex-col p-1">
        <button
          v-for="option in options"
          :key="option.value"
          type="button"
          class="flex gap-3 px-3 py-2 rounded-lg text-start hover:bg-n-alpha-1"
          @click="choose(option.value)"
        >
          <span
            class="mt-1.5 size-2 flex-shrink-0 rounded-full"
            :class="mode === option.value ? 'bg-n-brand' : 'bg-transparent'"
          />
          <span class="flex flex-col">
            <span class="text-sm text-n-slate-12">{{ option.title }}</span>
            <span class="text-xs text-n-slate-11">{{
              option.description
            }}</span>
          </span>
        </button>
      </div>
      <p class="mb-0 px-4 py-2 text-xs border-t border-n-weak text-n-slate-10">
        {{ $t('SOUND_MODE.CALLS_NOTE') }}
      </p>
    </div>
  </div>
</template>
