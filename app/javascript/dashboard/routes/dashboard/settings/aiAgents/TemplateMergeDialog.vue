<script setup>
import { computed, ref } from 'vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import {
  MERGED_FIELDS,
  composeHandoff,
  composeText,
  countStatuses,
} from './templateMerge';

// "Atualizar pelo modelo", step 2: what the template changes, section by section. What only the
// template changed updates, what only the company changed stays, and where both changed the
// administrator picks (the company's text comes picked). Applying fills the form; Salvar saves.
const emit = defineEmits(['apply']);

const dialogRef = ref(null);
const data = ref(null);
const showMine = ref(false);

const counts = computed(() =>
  data.value ? countStatuses(data.value.merge) : {}
);

const listed = field =>
  (data.value?.merge[field] || []).filter(
    entry =>
      entry.status === 'conflict' || (showMine.value && entry.status === 'mine')
  );

const hasListed = computed(() =>
  MERGED_FIELDS.some(field => listed(field).length)
);

const open = merged => {
  data.value = merged;
  showMine.value = false;
  dialogRef.value?.open();
};

const apply = () => {
  const { merge } = data.value;
  emit('apply', {
    prompt: composeText(merge.prompt),
    internal_base: composeText(merge.internal_base),
    handoff_description: composeHandoff(merge.handoff_description),
    tools: [...merge.tools],
    template_key: data.value.template_key,
    template_values: data.value.template_values,
    template_version: data.value.template_version,
    template_snapshot: data.value.template_snapshot,
  });
  dialogRef.value?.close();
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="3xl"
    overflow-y-auto
    :title="$t('AI_AGENTS.MERGE.TITLE')"
    :description="$t('AI_AGENTS.MERGE.DESCRIPTION')"
    :confirm-button-label="$t('AI_AGENTS.MERGE.APPLY')"
    @confirm="apply"
  >
    <div v-if="data" class="flex flex-col gap-4">
      <div class="grid grid-cols-2 gap-2 sm:grid-cols-4">
        <div
          v-for="status in ['auto', 'mine', 'conflict', 'same']"
          :key="status"
          class="flex flex-col gap-0.5 p-3 rounded-lg bg-n-alpha-1"
        >
          <span class="text-heading-2 text-n-slate-12">
            {{ counts[status] }}
          </span>
          <span class="text-label-small text-n-slate-11">
            {{ $t(`AI_AGENTS.MERGE.STATUS.${status.toUpperCase()}`) }}
          </span>
        </div>
      </div>

      <label class="flex items-center gap-2 text-label-small text-n-slate-11">
        <input v-model="showMine" type="checkbox" />
        {{ $t('AI_AGENTS.MERGE.SHOW_MINE') }}
      </label>

      <p v-if="!hasListed" class="text-body-main text-n-slate-11">
        {{ $t('AI_AGENTS.MERGE.NOTHING_TO_PICK') }}
      </p>

      <template v-for="field in MERGED_FIELDS" :key="field">
        <section v-if="listed(field).length" class="flex flex-col gap-3">
          <h3 class="text-heading-3 text-n-slate-12">
            {{ $t(`AI_AGENTS.MERGE.FIELDS.${field.toUpperCase()}`) }}
          </h3>
          <div
            v-for="entry in listed(field)"
            :key="entry.key"
            class="flex flex-col gap-2 p-3 rounded-lg outline outline-1 outline-n-weak"
          >
            <span class="text-label-small text-n-slate-12">
              {{ entry.key || $t('AI_AGENTS.MERGE.OPENING') }}
            </span>
            <div class="grid gap-2 md:grid-cols-2">
              <button
                v-for="side in ['mine', 'theirs']"
                :key="side"
                type="button"
                class="flex flex-col gap-1 p-2 text-start rounded-lg outline outline-1"
                :class="
                  entry.choice === side
                    ? 'outline-n-blue-8 bg-n-blue-2'
                    : 'outline-n-weak'
                "
                @click="entry.choice = side"
              >
                <span class="text-label-small text-n-slate-11">
                  {{
                    side === 'mine'
                      ? $t('AI_AGENTS.MERGE.KEEP_MINE')
                      : $t('AI_AGENTS.MERGE.USE_TEMPLATE')
                  }}
                </span>
                <pre
                  class="m-0 overflow-y-auto font-sans whitespace-pre-wrap max-h-60 text-label-small text-n-slate-12"
                  >{{
                    entry[side].trim() || $t('AI_AGENTS.MERGE.EMPTY_SIDE')
                  }}</pre
                >
              </button>
            </div>
          </div>
        </section>
      </template>
    </div>
  </Dialog>
</template>
