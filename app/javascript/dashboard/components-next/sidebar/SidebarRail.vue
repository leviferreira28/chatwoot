<script setup>
import { useI18n } from 'vue-i18n';
import Icon from 'next/icon/Icon.vue';
import Logo from 'next/icon/Logo.vue';

// The menu's icon rail: one button per area (Atendimento, Gestão, IA...). A click opens the
// area's items in the panel beside it, or closes the panel when that area is already open;
// with the panel closed, resting on a button shows the area's items over the screen.
defineProps({
  sections: { type: Array, required: true },
  activeKey: { type: String, default: null },
  isPanelOpen: { type: Boolean, default: true },
  unreadKeys: { type: Array, default: () => [] },
  homeRoute: { type: Object, required: true },
});

const emit = defineEmits(['select', 'peek']);

const { t } = useI18n();
</script>

<template>
  <nav
    :aria-label="t('SIDEBAR.RAIL_LABEL')"
    class="hidden md:flex flex-col items-center flex-shrink-0 gap-1 w-[5rem] py-3 ltr:border-r rtl:border-l border-n-weak"
  >
    <router-link
      v-tooltip.right="$t('SIDEBAR.GO_HOME')"
      :to="homeRoute"
      class="grid place-content-center size-9 mb-2 rounded-lg hover:bg-n-alpha-2"
      :aria-label="$t('SIDEBAR.GO_HOME')"
    >
      <Logo class="size-5" />
    </router-link>
    <button
      v-for="section in sections"
      :key="section.key"
      v-tooltip.right="t(`SIDEBAR_SECTIONS.${section.key}`)"
      type="button"
      class="relative flex flex-col items-center gap-1 w-[4.5rem] py-2 rounded-xl text-xxs leading-tight"
      :class="
        activeKey === section.key && isPanelOpen
          ? 'bg-n-brand/10 text-n-brand'
          : activeKey === section.key
            ? 'text-n-brand hover:bg-n-alpha-2'
            : 'text-n-slate-11 hover:bg-n-alpha-2 hover:text-n-slate-12'
      "
      :aria-pressed="activeKey === section.key && isPanelOpen"
      @click="emit('select', section.key)"
      @mouseenter="emit('peek', section.key)"
    >
      <Icon :icon="section.icon" class="size-5" />
      <span class="w-full px-0.5 text-center break-words">
        {{ t(`SIDEBAR_RAIL.${section.key}`) }}
      </span>
      <span
        v-if="unreadKeys.includes(section.key)"
        class="absolute top-1.5 end-3.5 size-2 rounded-full bg-n-teal-9 ring-2 ring-n-sidebar"
      />
    </button>
    <div class="flex flex-col items-center gap-2 mt-auto">
      <slot name="bottom" />
    </div>
  </nav>
</template>
