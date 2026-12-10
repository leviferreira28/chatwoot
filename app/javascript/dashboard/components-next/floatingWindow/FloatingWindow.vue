<script setup>
import { computed, ref } from 'vue';
import {
  StorageSerializers,
  useDraggable,
  useElementSize,
  useStorage,
  useWindowSize,
} from '@vueuse/core';
import Button from 'dashboard/components-next/button/Button.vue';

// A small window that floats over the dashboard. Agents drag it by the header and
// its position is remembered per browser, so it never has to cover their work.
const props = defineProps({
  title: {
    type: String,
    required: true,
  },
  storageKey: {
    type: String,
    required: true,
  },
  // Width in rem
  width: {
    type: Number,
    default: 20,
  },
  // Height in rem of the content area; 0 lets the content decide
  height: {
    type: Number,
    default: 0,
  },
  closable: {
    type: Boolean,
    default: true,
  },
  // Extra distance in rem from the right edge for the first opening, so windows
  // that open together don't stack
  defaultEndOffset: {
    type: Number,
    default: 0,
  },
});

const emit = defineEmits(['close']);

const REM_PX = 16;
// Below this width (Tailwind md) the window becomes a sheet across the bottom
const PHONE_MAX_WIDTH_PX = 768;
const EDGE_GAP_PX = 16;
const DEFAULT_TOP_PX = 64;

const windowRef = ref(null);
const handleRef = ref(null);
const isMinimized = ref(false);

const { width: viewportWidth, height: viewportHeight } = useWindowSize();
const { width: windowWidth, height: windowHeight } = useElementSize(
  windowRef,
  undefined,
  { box: 'border-box' }
);

const savedPosition = useStorage(
  `kzchat-floating-window-${props.storageKey}`,
  null,
  undefined,
  { serializer: StorageSerializers.object }
);

const defaultPosition = () => ({
  x:
    window.innerWidth -
    (props.width + props.defaultEndOffset) * REM_PX -
    EDGE_GAP_PX,
  y: DEFAULT_TOP_PX,
});

const { x, y } = useDraggable(windowRef, {
  handle: handleRef,
  initialValue: savedPosition.value || defaultPosition(),
  preventDefault: true,
  onEnd: position => {
    savedPosition.value = { x: position.x, y: position.y };
  },
});

const clamp = (value, max) => Math.min(Math.max(value, 0), Math.max(max, 0));

// Keeps the window on screen when the browser is resized or a saved position
// came from a larger screen
const isPhone = computed(() => viewportWidth.value < PHONE_MAX_WIDTH_PX);

const positionStyle = computed(() => {
  if (isPhone.value) {
    return { left: '0px', bottom: '0px', width: '100%', maxHeight: '100%' };
  }
  return {
    left: `${clamp(x.value, viewportWidth.value - windowWidth.value)}px`,
    top: `${clamp(y.value, viewportHeight.value - windowHeight.value)}px`,
    width: `${props.width}rem`,
  };
});

const bodyStyle = computed(() =>
  props.height ? { height: `${props.height}rem` } : undefined
);
</script>

<template>
  <div
    ref="windowRef"
    class="fixed z-50 flex flex-col overflow-hidden rounded-t-2xl md:rounded-2xl bg-n-surface-1 outline outline-1 -outline-offset-1 outline-n-weak shadow-xl"
    :style="positionStyle"
  >
    <header
      ref="handleRef"
      class="flex items-center gap-2 ps-3 pe-1.5 py-1.5 cursor-move select-none border-b border-n-weak bg-n-alpha-1"
    >
      <span class="i-lucide-grip-vertical size-4 text-n-slate-10" />
      <div class="flex items-center flex-1 min-w-0 gap-2">
        <slot name="title">
          <span class="text-label-small text-n-slate-12 truncate">
            {{ title }}
          </span>
        </slot>
      </div>
      <slot name="actions" />
      <Button
        v-tooltip.top="
          isMinimized
            ? $t('FLOATING_WINDOW.RESTORE')
            : $t('FLOATING_WINDOW.MINIMIZE')
        "
        :icon="isMinimized ? 'i-lucide-chevron-down' : 'i-lucide-minus'"
        ghost
        slate
        xs
        @click="isMinimized = !isMinimized"
      />
      <Button
        v-if="closable"
        v-tooltip.top="$t('FLOATING_WINDOW.CLOSE')"
        icon="i-lucide-x"
        ghost
        slate
        xs
        @click="emit('close')"
      />
    </header>
    <div v-show="!isMinimized" class="flex flex-col min-h-0" :style="bodyStyle">
      <slot />
    </div>
  </div>
</template>
