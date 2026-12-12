<script setup>
import { computed, ref, watch } from 'vue';
import { useRoute } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useSidebarContext } from './provider';
import SidebarGroup from './SidebarGroup.vue';
import { containsRoute, hasAllowedLink } from './sidebarSections';

// One group of the sidebar (ZPRO style): an uppercase title with a colored bar that folds
// the group, and its entries, split under small sub-titles when it has them. In the icon
// rail the title becomes a thin line and the entries always show. A click on the title
// always opens or closes it; going to a page of a closed group opens it until the
// agent closes it again.
const props = defineProps({
  sectionKey: { type: String, required: true },
  color: { type: String, required: true },
  groups: { type: Array, required: true },
  isOpen: { type: Boolean, default: false },
});

const emit = defineEmits(['toggle']);

const { t } = useI18n();
const route = useRoute();
const { isAllowed, isCollapsed, resolvePath } = useSidebarContext();

const visibleGroups = computed(() =>
  props.groups
    .map(group => ({
      ...group,
      items: group.items.filter(item => hasAllowedLink(item, isAllowed)),
    }))
    .filter(group => group.items.length)
);

const hasActivePage = computed(() =>
  visibleGroups.value.some(group =>
    group.items.some(item => containsRoute(item, route, resolvePath))
  )
);

const openedByNavigation = ref(false);

// Only when arriving from another group: moving between pages of this group, or opening
// another conversation, keeps the agent's choice
watch(
  hasActivePage,
  isActive => {
    openedByNavigation.value = isActive;
  },
  { immediate: true }
);

const isExpanded = computed(() => props.isOpen || openedByNavigation.value);

const toggle = () => {
  if (isExpanded.value) {
    openedByNavigation.value = false;
    if (props.isOpen) emit('toggle');
    return;
  }
  emit('toggle');
};
</script>

<!-- eslint-disable-next-line vue/no-root-v-if -->
<template>
  <li v-if="visibleGroups.length" class="grid gap-1 min-w-0 list-none">
    <div v-if="isCollapsed" class="mx-auto my-1 w-8 h-px bg-n-weak" />
    <button
      v-else
      type="button"
      class="flex items-center gap-2 px-1.5 h-7 w-full min-w-0 rounded-md bg-n-alpha-1 hover:bg-n-alpha-2 text-n-slate-11 hover:text-n-slate-12"
      :aria-expanded="isExpanded"
      @click="toggle"
    >
      <span class="flex-shrink-0 w-0.5 h-3.5 rounded-full" :class="color" />
      <span
        class="flex-grow min-w-0 text-xxs font-semibold tracking-wider uppercase truncate text-start"
      >
        {{ t(`SIDEBAR_SECTIONS.${sectionKey}`) }}
      </span>
      <span
        class="flex-shrink-0 size-3.5 i-lucide-chevron-right transition-transform"
        :class="{ 'rotate-90': isExpanded }"
      />
    </button>
    <ul
      v-show="isCollapsed || isExpanded"
      class="flex flex-col gap-1 m-0 list-none min-w-0"
      :class="{ 'items-center': isCollapsed }"
    >
      <template
        v-for="(group, index) in visibleGroups"
        :key="group.key || index"
      >
        <li
          v-if="group.key && !isCollapsed"
          class="px-2 pt-1 text-xxs font-medium tracking-wide uppercase text-n-slate-10"
        >
          {{ t(`SIDEBAR_SECTIONS.${group.key}`) }}
        </li>
        <SidebarGroup
          v-for="item in group.items"
          :key="item.name"
          v-bind="item"
        />
      </template>
    </ul>
  </li>
</template>
