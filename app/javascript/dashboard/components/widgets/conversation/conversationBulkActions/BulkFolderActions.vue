<script setup>
import { computed, useTemplateRef } from 'vue';
import { useI18n } from 'vue-i18n';
import { useToggle } from '@vueuse/core';
import { vOnClickOutside } from '@vueuse/components';
import { useConversationFolders } from 'dashboard/composables/useConversationFolders';
import Button from 'dashboard/components-next/button/Button.vue';
import DropdownMenu from 'dashboard/components-next/dropdown-menu/DropdownMenu.vue';

// "Minhas pastas" in the selection bar: add the selected conversations to a folder or,
// inside a folder, take them out of it
const props = defineProps({
  // The folder being listed, if any
  folderId: { type: [String, Number], default: 0 },
});

const emit = defineEmits(['add', 'remove']);

const { t } = useI18n();
const containerRef = useTemplateRef('containerRef');
const [showDropdown, toggleDropdown] = useToggle(false);
const { folders } = useConversationFolders();

const menuItems = computed(() => {
  const items = folders.value
    .filter(folder => folder.id !== Number(props.folderId))
    .map(folder => ({
      action: 'add',
      value: folder.id,
      label: folder.name,
      icon: 'i-lucide-folder-plus',
    }));
  if (props.folderId) {
    items.unshift({
      action: 'remove',
      value: Number(props.folderId),
      label: t('KZ_FOLDERS.REMOVE_FROM_THIS'),
      icon: 'i-lucide-folder-minus',
    });
  }
  return items;
});

const handleAction = ({ action, value }) => {
  if (action === 'remove') {
    emit('remove', value);
  } else {
    emit('add', value);
  }
  toggleDropdown(false);
};
</script>

<template>
  <div ref="containerRef" class="relative">
    <Button
      v-tooltip="$t('KZ_FOLDERS.BULK_TOOLTIP')"
      icon="i-lucide-folder"
      slate
      xs
      ghost
      :class="{ 'bg-n-alpha-2': showDropdown }"
      @click="toggleDropdown()"
    />
    <DropdownMenu
      v-if="showDropdown"
      v-on-click-outside="[
        () => toggleDropdown(false),
        { ignore: [containerRef] },
      ]"
      :menu-items="menuItems"
      class="end-2 bottom-8 w-60 max-h-80"
      @action="handleAction"
    >
      <template v-if="!menuItems.length" #footer>
        <p class="px-2 py-1 mb-0 text-xs text-n-slate-11">
          {{ $t('KZ_FOLDERS.NO_FOLDERS') }}
        </p>
      </template>
    </DropdownMenu>
  </div>
</template>
