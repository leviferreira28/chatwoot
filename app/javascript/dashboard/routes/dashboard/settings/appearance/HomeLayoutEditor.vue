<script setup>
import { computed } from 'vue';
import { useI18n } from 'vue-i18n';
import { arrangeHomeBlocks, moveHomeBlock } from 'dashboard/helper/homeLayout';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// "Tela Início" in Aparência: the blocks everyone sees on the home page, in order, the
// welcome text under the greeting and the team announcement
const layout = defineModel({ type: Object, required: true });

const { t } = useI18n();

const blockLabels = computed(() => ({
  greeting: t('APPEARANCE.HOME.BLOCKS.GREETING'),
  announcement: t('APPEARANCE.HOME.BLOCKS.ANNOUNCEMENT'),
  daily_message: t('APPEARANCE.HOME.BLOCKS.DAILY_MESSAGE'),
  main_cards: t('APPEARANCE.HOME.BLOCKS.MAIN_CARDS'),
  now: t('APPEARANCE.HOME.BLOCKS.NOW'),
  recent: t('APPEARANCE.HOME.BLOCKS.RECENT'),
  shortcuts: t('APPEARANCE.HOME.BLOCKS.SHORTCUTS'),
}));

const blocks = computed(() => arrangeHomeBlocks(layout.value));
const announcement = computed(() => layout.value.announcement || {});

const setBlocks = list => {
  layout.value = { ...layout.value, blocks: list };
};
const move = (index, offset) =>
  setBlocks(moveHomeBlock(blocks.value, index, offset));
const toggle = index =>
  setBlocks(
    blocks.value.map((block, position) =>
      position === index ? { ...block, visible: !block.visible } : block
    )
  );

const setWelcome = value => {
  layout.value = { ...layout.value, welcome: value };
};
const setAnnouncement = (field, value) => {
  layout.value = {
    ...layout.value,
    announcement: { ...announcement.value, [field]: value },
  };
};
</script>

<template>
  <div class="flex flex-col gap-6">
    <div class="flex flex-col gap-2">
      <span class="text-label-small text-n-slate-11">
        {{ $t('APPEARANCE.HOME.BLOCKS_TITLE') }}
      </span>
      <ul class="flex flex-col gap-1 m-0 p-0 list-none max-w-md">
        <li
          v-for="(block, index) in blocks"
          :key="block.key"
          class="flex items-center gap-2 px-3 py-2 rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
          :class="block.visible ? '' : 'opacity-60'"
        >
          <Switch
            :model-value="block.visible"
            @update:model-value="toggle(index)"
          />
          <span class="flex-1 text-body-main text-n-slate-12">
            {{ blockLabels[block.key] }}
          </span>
          <Button
            v-tooltip.top="$t('APPEARANCE.HOME.MOVE_UP')"
            icon="i-lucide-arrow-up"
            ghost
            slate
            xs
            :disabled="index === 0"
            @click="move(index, -1)"
          />
          <Button
            v-tooltip.top="$t('APPEARANCE.HOME.MOVE_DOWN')"
            icon="i-lucide-arrow-down"
            ghost
            slate
            xs
            :disabled="index === blocks.length - 1"
            @click="move(index, 1)"
          />
        </li>
      </ul>
    </div>

    <label
      class="flex flex-col gap-1 max-w-xl text-label-small text-n-slate-11"
    >
      {{ $t('APPEARANCE.HOME.WELCOME') }}
      <input
        :value="layout.welcome || ''"
        type="text"
        maxlength="200"
        class="!mb-0"
        :placeholder="$t('APPEARANCE.HOME.WELCOME_PLACEHOLDER')"
        @input="setWelcome($event.target.value)"
      />
    </label>

    <div class="flex flex-col gap-3 max-w-xl">
      <label class="flex items-center gap-2 text-body-main text-n-slate-12">
        <Switch
          :model-value="!!announcement.enabled"
          @update:model-value="setAnnouncement('enabled', $event)"
        />
        {{ $t('APPEARANCE.HOME.ANNOUNCEMENT_ENABLED') }}
      </label>
      <template v-if="announcement.enabled">
        <input
          :value="announcement.title || ''"
          type="text"
          maxlength="80"
          class="!mb-0"
          :placeholder="$t('APPEARANCE.HOME.ANNOUNCEMENT_TITLE')"
          @input="setAnnouncement('title', $event.target.value)"
        />
        <textarea
          :value="announcement.text || ''"
          maxlength="600"
          rows="3"
          class="!mb-0"
          :placeholder="$t('APPEARANCE.HOME.ANNOUNCEMENT_TEXT')"
          @input="setAnnouncement('text', $event.target.value)"
        />
        <div class="grid gap-2 sm:grid-cols-[2fr_1fr]">
          <input
            :value="announcement.link_url || ''"
            type="url"
            maxlength="500"
            class="!mb-0"
            :placeholder="$t('APPEARANCE.HOME.ANNOUNCEMENT_LINK_URL')"
            @input="setAnnouncement('link_url', $event.target.value.trim())"
          />
          <input
            :value="announcement.link_label || ''"
            type="text"
            maxlength="40"
            class="!mb-0"
            :placeholder="$t('APPEARANCE.HOME.ANNOUNCEMENT_LINK_LABEL')"
            @input="setAnnouncement('link_label', $event.target.value)"
          />
        </div>
        <slot name="image" />
      </template>
    </div>
  </div>
</template>
