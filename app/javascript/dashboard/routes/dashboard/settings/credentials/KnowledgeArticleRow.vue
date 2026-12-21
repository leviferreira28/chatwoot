<script setup>
import { useI18n } from 'vue-i18n';
import Button from 'dashboard/components-next/button/Button.vue';
import Checkbox from 'dashboard/components-next/checkbox/Checkbox.vue';

// One item of the knowledge base list: what it is, how the AI agents use it, and its actions
defineProps({
  article: { type: Object, required: true },
  selected: { type: Boolean, default: false },
  busy: { type: Boolean, default: false },
});

const emit = defineEmits(['toggle', 'refresh', 'edit', 'remove']);

const SOURCE_ICONS = {
  text: 'i-lucide-file-text',
  file: 'i-lucide-paperclip',
  url: 'i-lucide-globe',
};
const MODE_BADGES = {
  search: 'bg-n-alpha-2 text-n-slate-11',
  always: 'bg-n-teal-3 text-n-teal-11',
  assistant: 'bg-n-iris-3 text-n-iris-11',
};

const { t } = useI18n();

const sizeLabel = article =>
  t('KNOWLEDGE_BASE.SIZE', { count: article.size.toLocaleString('pt-BR') });
</script>

<template>
  <div
    class="flex items-start gap-3 p-3 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
  >
    <Checkbox class="mt-0.5" :model-value="selected" @change="emit('toggle')" />
    <span
      class="mt-0.5 size-4 shrink-0 text-n-slate-11"
      :class="SOURCE_ICONS[article.source]"
    />
    <div class="flex flex-col flex-1 min-w-0 gap-0.5">
      <span class="text-body-main font-medium text-n-slate-12 truncate">
        {{ article.title }}
      </span>
      <span class="text-label-small text-n-slate-11 truncate">
        {{ article.source_url || article.file_name || sizeLabel(article) }}
      </span>
      <span class="text-label-small text-n-slate-10 line-clamp-2">
        {{ article.content }}
      </span>
      <div class="flex flex-wrap gap-1 mt-1">
        <span
          class="px-1.5 py-0.5 rounded-md text-label-small"
          :class="MODE_BADGES[article.agent_mode]"
        >
          {{ $t(`KNOWLEDGE_BASE.AGENTS.MODES.${article.agent_mode}`) }}
        </span>
        <span
          v-if="!article.active"
          class="px-1.5 py-0.5 rounded-md text-label-small bg-n-ruby-3 text-n-ruby-11"
        >
          {{ $t('KNOWLEDGE_BASE.AGENTS.INACTIVE') }}
        </span>
        <span
          v-if="article.category"
          class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
        >
          {{ article.category }}
        </span>
        <span
          class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
        >
          {{
            article.agents.length
              ? article.agents.join(', ')
              : $t('KNOWLEDGE_BASE.AGENTS.ALL')
          }}
        </span>
      </div>
    </div>
    <div class="flex gap-1 shrink-0">
      <Button
        v-if="article.source === 'url'"
        v-tooltip.top="$t('KNOWLEDGE_BASE.REFRESH')"
        icon="i-lucide-refresh-cw"
        :is-loading="busy"
        slate
        ghost
        xs
        @click="emit('refresh')"
      />
      <Button
        v-tooltip.top="$t('KNOWLEDGE_BASE.EDIT')"
        icon="i-lucide-pencil"
        slate
        ghost
        xs
        @click="emit('edit')"
      />
      <Button
        v-tooltip.top="$t('KNOWLEDGE_BASE.DELETE')"
        icon="i-lucide-trash-2"
        ruby
        ghost
        xs
        @click="emit('remove')"
      />
    </div>
  </div>
</template>
