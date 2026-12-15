<script setup>
import { computed, nextTick, onMounted, ref } from 'vue';
import { useUISettings } from 'dashboard/composables/useUISettings';
import {
  NOVIDADES_TOUR_DONE_KEY,
  NOVIDADES_TOUR_STEPS,
  useGuidedTour,
} from 'dashboard/composables/useGuidedTour';
import Button from 'dashboard/components-next/button/Button.vue';
import {
  CHANGELOG,
  CHANGELOG_AREAS,
  groupByUpdate,
  isNewEntry,
  latestChangelogDate,
} from './changelog';

// "Novidades": what changed in KzChat, by update (its new features and its fixes) or by
// area, with the entries that arrived since the agent's last visit marked as new
const SEEN_SETTING = 'kz_changelog_seen';
const VIEWS = Object.freeze({ UPDATE: 'update', AREA: 'area' });

const { uiSettings, updateUISettings } = useUISettings();
const { startTour, isOpen: isTourOpen } = useGuidedTour();
const lastSeen = ref('');
const selectedArea = ref('');
const view = ref(VIEWS.UPDATE);

const updates = computed(() => groupByUpdate(CHANGELOG));

const areas = computed(() =>
  CHANGELOG_AREAS.filter(
    area => !selectedArea.value || area === selectedArea.value
  )
    .map(area => ({
      key: area,
      entries: CHANGELOG.filter(entry => entry.area === area).sort((a, b) =>
        b.date.localeCompare(a.date)
      ),
    }))
    .filter(area => area.entries.length)
);

const formatDate = date => date.split('-').reverse().join('/');

const startNovidadesTour = () => {
  view.value = VIEWS.UPDATE;
  nextTick(() => startTour(NOVIDADES_TOUR_STEPS, NOVIDADES_TOUR_DONE_KEY));
};

onMounted(() => {
  lastSeen.value = uiSettings.value[SEEN_SETTING] || '';
  const latest = latestChangelogDate(CHANGELOG);
  if (latest !== lastSeen.value) updateUISettings({ [SEEN_SETTING]: latest });
  // First visit: a short tour of the page, unless the main tour is still on screen
  if (uiSettings.value[NOVIDADES_TOUR_DONE_KEY] !== true && !isTourOpen.value) {
    startNovidadesTour();
  }
});
</script>

<template>
  <section class="flex-1 overflow-y-auto">
    <div class="max-w-3xl px-6 py-8 mx-auto flex flex-col gap-6">
      <header class="flex flex-col gap-1">
        <div class="flex items-center justify-between gap-3">
          <h1 class="text-heading-1 text-n-slate-12">
            {{ $t('NOVIDADES.TITLE') }}
          </h1>
          <Button
            data-tour="novidades-replay"
            :label="$t('NOVIDADES.TOUR')"
            icon="i-lucide-route"
            slate
            faded
            sm
            @click="startNovidadesTour"
          />
        </div>
        <p class="text-body-main text-n-slate-11">
          {{ $t('NOVIDADES.DESCRIPTION') }}
        </p>
      </header>
      <div
        data-tour="novidades-views"
        class="flex gap-1 p-0.5 self-start rounded-lg bg-n-alpha-2"
      >
        <button
          v-for="option in [VIEWS.UPDATE, VIEWS.AREA]"
          :key="option"
          type="button"
          class="px-3 py-1 rounded-md text-label-small"
          :class="
            view === option
              ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="view = option"
        >
          {{
            option === VIEWS.UPDATE
              ? $t('NOVIDADES.BY_UPDATE')
              : $t('NOVIDADES.BY_AREA')
          }}
        </button>
      </div>

      <template v-if="view === VIEWS.UPDATE">
        <section
          v-for="(update, index) in updates"
          :key="update.date"
          :data-tour="index === 0 ? 'novidades-latest' : undefined"
          class="flex flex-col gap-3"
        >
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t('NOVIDADES.UPDATE_OF', { date: formatDate(update.date) }) }}
          </h2>
          <template
            v-for="group in [
              { key: 'FEATURES', entries: update.features },
              { key: 'FIXES', entries: update.fixes },
            ]"
            :key="group.key"
          >
            <div v-if="group.entries.length" class="flex flex-col gap-2">
              <h3
                class="flex items-center gap-1.5 text-label-small font-medium uppercase tracking-wide"
                :class="
                  group.key === 'FIXES' ? 'text-n-amber-11' : 'text-n-teal-11'
                "
              >
                <span
                  class="size-3.5"
                  :class="
                    group.key === 'FIXES'
                      ? 'i-lucide-wrench'
                      : 'i-lucide-sparkles'
                  "
                />
                {{ $t(`NOVIDADES.${group.key}`) }}
              </h3>
              <article
                v-for="entry in group.entries"
                :key="entry.key"
                class="flex flex-col gap-1 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
              >
                <div class="flex items-center gap-2">
                  <h4 class="text-body-main font-medium text-n-slate-12">
                    {{ $t(`NOVIDADES.ENTRIES.${entry.key}.TITLE`) }}
                  </h4>
                  <span
                    v-if="isNewEntry(entry, lastSeen)"
                    data-tour="novidades-new"
                    class="px-1.5 py-px rounded-md bg-n-teal-3 text-n-teal-11 text-xxs font-medium"
                  >
                    {{ $t('NOVIDADES.NEW') }}
                  </span>
                  <span class="ms-auto text-label-small text-n-slate-10">
                    {{ $t(`NOVIDADES.AREAS.${entry.area}`) }}
                  </span>
                </div>
                <p class="text-body-main text-n-slate-11">
                  {{ $t(`NOVIDADES.ENTRIES.${entry.key}.TEXT`) }}
                </p>
              </article>
            </div>
          </template>
        </section>
      </template>

      <template v-else>
        <div class="flex flex-wrap gap-2">
          <button
            v-for="area in ['', ...CHANGELOG_AREAS]"
            :key="area || 'all'"
            type="button"
            class="px-3 py-1 rounded-full text-label-small outline outline-1"
            :class="
              selectedArea === area
                ? 'bg-n-brand/10 text-n-brand outline-n-brand'
                : 'text-n-slate-11 outline-n-weak hover:bg-n-alpha-1'
            "
            @click="selectedArea = area"
          >
            {{ area ? $t(`NOVIDADES.AREAS.${area}`) : $t('NOVIDADES.ALL') }}
          </button>
        </div>
        <div v-for="area in areas" :key="area.key" class="flex flex-col gap-3">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t(`NOVIDADES.AREAS.${area.key}`) }}
          </h2>
          <article
            v-for="entry in area.entries"
            :key="entry.key"
            class="flex flex-col gap-1 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
          >
            <div class="flex items-center gap-2">
              <h3 class="text-body-main font-medium text-n-slate-12">
                {{ $t(`NOVIDADES.ENTRIES.${entry.key}.TITLE`) }}
              </h3>
              <span
                v-if="isNewEntry(entry, lastSeen)"
                class="px-1.5 py-px rounded-md bg-n-teal-3 text-n-teal-11 text-xxs font-medium"
              >
                {{ $t('NOVIDADES.NEW') }}
              </span>
              <span
                class="ms-auto text-label-small text-n-slate-10 tabular-nums"
              >
                {{ formatDate(entry.date) }}
              </span>
            </div>
            <p class="text-body-main text-n-slate-11">
              {{ $t(`NOVIDADES.ENTRIES.${entry.key}.TEXT`) }}
            </p>
          </article>
        </div>
      </template>
    </div>
  </section>
</template>
