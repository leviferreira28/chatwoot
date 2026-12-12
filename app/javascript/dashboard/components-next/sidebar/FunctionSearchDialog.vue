<script setup>
import { computed, nextTick, ref, watch } from 'vue';
import { useRouter } from 'vue-router';
import { searchFunctions } from 'dashboard/helper/functionSearch';

// Search of the system's functions, opened from the sidebar search: type, pick with the
// arrows and Enter, and the page opens
const props = defineProps({
  entries: { type: Array, required: true },
});

const router = useRouter();
const isOpen = ref(false);
const query = ref('');
const highlighted = ref(0);
const inputRef = ref(null);

const results = computed(() => searchFunctions(props.entries, query.value));
watch(results, () => {
  highlighted.value = 0;
});

const open = () => {
  query.value = '';
  isOpen.value = true;
  nextTick(() => inputRef.value?.focus());
};
const close = () => {
  isOpen.value = false;
};

const choose = entry => {
  if (!entry) return;
  close();
  router.push(entry.to);
};

const move = step => {
  const count = results.value.length;
  if (!count) return;
  highlighted.value = (highlighted.value + step + count) % count;
};

defineExpose({ open });
</script>

<template>
  <Teleport v-if="isOpen" to="body">
    <div
      class="fixed inset-0 z-[100] flex items-start justify-center pt-[12vh] px-4 bg-black/40"
      @click.self="close"
    >
      <div
        class="w-full max-w-lg overflow-hidden rounded-xl bg-n-solid-1 shadow-lg outline outline-1 outline-n-weak"
      >
        <label class="flex items-center gap-2 px-4 border-b border-n-weak">
          <span class="i-lucide-search size-4 text-n-slate-10" />
          <input
            ref="inputRef"
            v-model="query"
            type="text"
            class="!mb-0 !border-0 !shadow-none !outline-none flex-1 h-12 bg-transparent text-body-main"
            :placeholder="$t('FUNCTION_SEARCH.PLACEHOLDER')"
            @keydown.down.prevent="move(1)"
            @keydown.up.prevent="move(-1)"
            @keydown.enter.prevent="choose(results[highlighted])"
            @keydown.esc.prevent="close"
          />
        </label>
        <ul v-if="results.length" class="max-h-[50vh] overflow-y-auto p-1">
          <li v-for="(entry, index) in results" :key="entry.key">
            <button
              type="button"
              class="flex items-center gap-2 w-full px-3 py-2 rounded-lg text-start"
              :class="index === highlighted ? 'bg-n-alpha-2' : ''"
              @mouseenter="highlighted = index"
              @click="choose(entry)"
            >
              <span
                :class="entry.icon || 'i-lucide-circle'"
                class="size-4 flex-shrink-0 text-n-slate-11"
              />
              <span class="truncate text-body-main text-n-slate-12">
                {{ entry.path.at(-1) }}
              </span>
              <span
                v-if="entry.path.length > 1"
                class="truncate ms-auto text-label-small text-n-slate-10"
              >
                {{ entry.path.slice(0, -1).join(' › ') }}
              </span>
            </button>
          </li>
        </ul>
        <p v-else class="px-4 py-4 text-label-small text-n-slate-11">
          {{ query ? $t('FUNCTION_SEARCH.EMPTY') : $t('FUNCTION_SEARCH.HINT') }}
        </p>
      </div>
    </div>
  </Teleport>
</template>
