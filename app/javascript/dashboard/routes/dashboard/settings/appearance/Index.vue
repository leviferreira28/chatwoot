<script setup>
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccountAppearance } from 'dashboard/composables/useAccountAppearance';
import {
  DEFAULT_PRIMARY_COLOR,
  PALETTES,
} from 'dashboard/helper/accountAppearance';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import ImagePicker from './ImagePicker.vue';
import HomeLayoutEditor from './HomeLayoutEditor.vue';
import AssistantMascot from 'dashboard/components-next/assistant/AssistantMascot.vue';

const { t } = useI18n();
const { appearance, apply, load, save } = useAccountAppearance();

const isLoading = ref(true);
const isSaving = ref(false);
const saved = ref({});

const appName = ref('');
const primaryColor = ref('');
const primaryColorDark = ref('');
const mascotColor = ref('');
const homeLayout = ref({});
const sidebarBackground = ref('');
const sidebarText = ref('');
const images = ref({
  logo: { file: null, removed: false },
  logo_dark: { file: null, removed: false },
  favicon: { file: null, removed: false },
  mascot_image: { file: null, removed: false },
  announcement_image: { file: null, removed: false },
});

const paletteLabels = computed(() => ({
  BLUE: t('APPEARANCE.PALETTES.BLUE'),
  OCEAN: t('APPEARANCE.PALETTES.OCEAN'),
  FOREST: t('APPEARANCE.PALETTES.FOREST'),
  SUNSET: t('APPEARANCE.PALETTES.SUNSET'),
  VIOLET: t('APPEARANCE.PALETTES.VIOLET'),
  ROSE: t('APPEARANCE.PALETTES.ROSE'),
  GRAPHITE: t('APPEARANCE.PALETTES.GRAPHITE'),
  INDIGO: t('APPEARANCE.PALETTES.INDIGO'),
  MINT: t('APPEARANCE.PALETTES.MINT'),
  SKY: t('APPEARANCE.PALETTES.SKY'),
  LAVENDER: t('APPEARANCE.PALETTES.LAVENDER'),
  SAND: t('APPEARANCE.PALETTES.SAND'),
  CORAL: t('APPEARANCE.PALETTES.CORAL'),
  TEAL: t('APPEARANCE.PALETTES.TEAL'),
}));

const colorFields = computed(() => [
  {
    key: 'primary',
    label: t('APPEARANCE.PRIMARY_COLOR'),
    model: primaryColor,
    fallback: DEFAULT_PRIMARY_COLOR,
  },
  {
    key: 'primaryDark',
    label: t('APPEARANCE.PRIMARY_COLOR_DARK'),
    model: primaryColorDark,
    fallback: primaryColor.value || DEFAULT_PRIMARY_COLOR,
  },
  {
    key: 'sidebarBackground',
    label: t('APPEARANCE.SIDEBAR_BACKGROUND'),
    model: sidebarBackground,
    fallback: '#F7F7F7',
  },
  {
    key: 'sidebarText',
    label: t('APPEARANCE.SIDEBAR_TEXT'),
    model: sidebarText,
    fallback: '#1C2024',
  },
]);

const fillForm = value => {
  saved.value = { ...value };
  appName.value = value.app_name || '';
  primaryColor.value = value.primary_color || '';
  primaryColorDark.value = value.primary_color_dark || '';
  mascotColor.value = value.mascot_color || '';
  homeLayout.value = { ...(value.home_layout || {}) };
  sidebarBackground.value = value.sidebar_background || '';
  sidebarText.value = value.sidebar_text || '';
  Object.values(images.value).forEach(image => {
    image.file = null;
    image.removed = false;
  });
};

const draftColors = computed(() => ({
  app_name: appName.value,
  primary_color: primaryColor.value,
  primary_color_dark: primaryColorDark.value,
  mascot_color: mascotColor.value,
  sidebar_background: sidebarBackground.value,
  sidebar_text: sidebarText.value,
}));

// Shows the colors on the whole dashboard while editing; leaving without saving
// puts the saved branding back
watch(draftColors, colors => {
  if (isLoading.value) return;
  apply({ ...saved.value, ...colors });
});

const usePalette = palette => {
  primaryColor.value = palette.primary;
  sidebarBackground.value = palette.sidebarBackground;
  sidebarText.value = palette.sidebarText;
};

const isPaletteActive = palette =>
  (primaryColor.value || DEFAULT_PRIMARY_COLOR).toUpperCase() ===
    palette.primary &&
  sidebarBackground.value.toUpperCase() === palette.sidebarBackground;

const buildFormData = () => {
  const formData = new FormData();
  Object.entries(draftColors.value).forEach(([key, value]) => {
    formData.append(key, value);
  });
  formData.append('home_layout', JSON.stringify(homeLayout.value));
  Object.entries(images.value).forEach(([key, image]) => {
    if (image.file) formData.append(key, image.file);
    if (image.removed) formData.append(`remove_${key}`, 'true');
  });
  return formData;
};

const saveAppearance = async () => {
  isSaving.value = true;
  try {
    await save(buildFormData());
    fillForm(appearance.value);
    useAlert(t('APPEARANCE.SAVED'));
  } catch (error) {
    useAlert(error?.response?.data?.message || t('APPEARANCE.SAVE_ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const resetToDefault = () => {
  appName.value = '';
  usePalette({ primary: '', sidebarBackground: '', sidebarText: '' });
  primaryColorDark.value = '';
  mascotColor.value = '';
  homeLayout.value = {};
  Object.values(images.value).forEach(image => {
    image.file = null;
    image.removed = true;
  });
};

onMounted(async () => {
  try {
    await load();
    fillForm(appearance.value);
  } catch (error) {
    useAlert(t('APPEARANCE.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
});

onBeforeUnmount(() => {
  apply(saved.value);
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('APPEARANCE.HEADER')"
        :description="$t('APPEARANCE.DESCRIPTION')"
        feature-name="appearance"
      >
        <template #actions>
          <Button
            :label="$t('APPEARANCE.RESET')"
            icon="i-lucide-rotate-ccw"
            slate
            faded
            sm
            @click="resetToDefault"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-10 max-w-4xl">
        <section class="flex flex-col gap-4">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t('APPEARANCE.BRANDING') }}
          </h2>
          <label
            class="flex flex-col gap-1 max-w-sm text-label-small text-n-slate-11"
          >
            {{ $t('APPEARANCE.APP_NAME') }}
            <input
              v-model="appName"
              type="text"
              maxlength="60"
              class="!mb-0"
              :placeholder="$t('APPEARANCE.APP_NAME_PLACEHOLDER')"
            />
          </label>
          <div class="flex flex-wrap gap-8">
            <ImagePicker
              v-model:file="images.logo.file"
              v-model:removed="images.logo.removed"
              :label="$t('APPEARANCE.LOGO')"
              :hint="$t('APPEARANCE.LOGO_HINT')"
              :current-url="saved.logo_url || ''"
            />
            <ImagePicker
              v-model:file="images.logo_dark.file"
              v-model:removed="images.logo_dark.removed"
              :label="$t('APPEARANCE.LOGO_DARK')"
              :hint="$t('APPEARANCE.LOGO_DARK_HINT')"
              :current-url="saved.logo_dark_url || ''"
              dark-preview
            />
            <ImagePicker
              v-model:file="images.favicon.file"
              v-model:removed="images.favicon.removed"
              :label="$t('APPEARANCE.FAVICON')"
              :hint="$t('APPEARANCE.FAVICON_HINT')"
              :current-url="saved.favicon_url || ''"
              square
            />
          </div>
        </section>

        <section class="flex flex-col gap-4">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t('APPEARANCE.COLORS') }}
          </h2>
          <p class="text-body-main text-n-slate-11">
            {{ $t('APPEARANCE.COLORS_HINT') }}
          </p>
          <div class="grid grid-cols-2 sm:grid-cols-4 gap-3">
            <button
              v-for="palette in PALETTES"
              :key="palette.key"
              type="button"
              class="flex items-center gap-3 p-3 rounded-lg text-start outline outline-1 -outline-offset-1 hover:bg-n-alpha-1"
              :class="
                isPaletteActive(palette)
                  ? 'outline-n-brand outline-2'
                  : 'outline-n-weak'
              "
              @click="usePalette(palette)"
            >
              <span class="flex -space-x-1">
                <span
                  class="size-5 rounded-full outline outline-2 outline-n-surface-1"
                  :style="{ backgroundColor: palette.primary }"
                />
                <span
                  class="size-5 rounded-full outline outline-2 outline-n-surface-1 bg-n-background"
                  :style="
                    palette.sidebarBackground
                      ? { backgroundColor: palette.sidebarBackground }
                      : undefined
                  "
                />
              </span>
              <span class="text-body-main text-n-slate-12">
                {{ paletteLabels[palette.key] }}
              </span>
            </button>
          </div>

          <div class="flex flex-wrap gap-6">
            <div
              v-for="field in colorFields"
              :key="field.key"
              class="flex flex-col gap-1 text-label-small text-n-slate-11"
            >
              {{ field.label }}
              <div class="flex items-center gap-2">
                <input
                  type="color"
                  class="!mb-0 size-9 p-0.5 rounded-md cursor-pointer"
                  :value="field.model.value || field.fallback"
                  @input="field.model.value = $event.target.value.toUpperCase()"
                />
                <input
                  v-model.trim="field.model.value"
                  type="text"
                  maxlength="7"
                  class="!mb-0 w-24 font-mono"
                  :placeholder="$t('APPEARANCE.DEFAULT_COLOR')"
                />
                <Button
                  v-if="field.model.value"
                  v-tooltip.top="$t('APPEARANCE.USE_DEFAULT')"
                  icon="i-lucide-x"
                  ghost
                  slate
                  xs
                  @click="field.model.value = ''"
                />
              </div>
            </div>
          </div>

          <div
            class="flex items-center gap-3 p-4 rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
          >
            <Button :label="$t('APPEARANCE.PREVIEW_BUTTON')" sm />
            <Button :label="$t('APPEARANCE.PREVIEW_BUTTON')" sm faded />
            <span class="text-n-brand text-body-main">
              {{ $t('APPEARANCE.PREVIEW_LINK') }}
            </span>
            <span class="size-3 rounded-full bg-n-brand" />
          </div>
        </section>

        <section class="flex flex-col gap-4">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t('APPEARANCE.MASCOT.TITLE') }}
          </h2>
          <p class="text-body-main text-n-slate-11">
            {{ $t('APPEARANCE.MASCOT.HINT') }}
          </p>
          <div class="flex flex-wrap items-start gap-8">
            <AssistantMascot size="size-40" frame="bust" still />
            <div class="flex flex-col gap-4">
              <div class="flex flex-col gap-1 text-label-small text-n-slate-11">
                {{ $t('APPEARANCE.MASCOT.COLOR') }}
                <div class="flex items-center gap-2">
                  <input
                    type="color"
                    class="!mb-0 size-9 p-0.5 rounded-md cursor-pointer"
                    :value="mascotColor || '#25D8FF'"
                    @input="mascotColor = $event.target.value.toUpperCase()"
                  />
                  <input
                    v-model.trim="mascotColor"
                    type="text"
                    maxlength="7"
                    class="!mb-0 w-24 font-mono"
                    :placeholder="$t('APPEARANCE.DEFAULT_COLOR')"
                  />
                </div>
              </div>
              <ImagePicker
                v-model:file="images.mascot_image.file"
                v-model:removed="images.mascot_image.removed"
                :label="$t('APPEARANCE.MASCOT.IMAGE')"
                :hint="$t('APPEARANCE.MASCOT.IMAGE_HINT')"
                :current-url="saved.mascot_image_url || ''"
                square
              />
            </div>
          </div>
        </section>

        <section class="flex flex-col gap-4">
          <h2 class="text-heading-3 text-n-slate-12">
            {{ $t('APPEARANCE.HOME.TITLE') }}
          </h2>
          <p class="text-body-main text-n-slate-11">
            {{ $t('APPEARANCE.HOME.HINT') }}
          </p>
          <HomeLayoutEditor v-model="homeLayout">
            <template #image>
              <ImagePicker
                v-model:file="images.announcement_image.file"
                v-model:removed="images.announcement_image.removed"
                :label="$t('APPEARANCE.HOME.ANNOUNCEMENT_IMAGE')"
                :current-url="saved.announcement_image_url || ''"
              />
            </template>
          </HomeLayoutEditor>
        </section>

        <Button
          :label="$t('APPEARANCE.SAVE')"
          :is-loading="isSaving"
          class="self-start"
          @click="saveAppearance"
        />
      </div>
    </template>
  </SettingsLayout>
</template>
