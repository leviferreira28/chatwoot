<script setup>
import { computed } from 'vue';
import Icon from 'next/icon/Icon.vue';
import * as Sentry from '@sentry/vue';
import FormSelect from 'v3/components/Form/Select.vue';

const props = defineProps({
  value: {
    type: String,
    required: true,
    validator: value =>
      ['ding', 'bell', 'chime', 'magic', 'ping'].includes(value),
  },
  label: {
    type: String,
    default: '',
  },
  // 0 to 100
  volume: {
    type: Number,
    default: 100,
  },
});

const emit = defineEmits(['change', 'volume']);

const alertTones = computed(() => [
  {
    value: 'ding',
    label: 'Ding',
  },
  {
    value: 'bell',
    label: 'Bell',
  },
  {
    value: 'chime',
    label: 'Chime',
  },
  {
    value: 'magic',
    label: 'Magic',
  },
  {
    value: 'ping',
    label: 'Ping',
  },
]);

const selectedValue = computed({
  get: () => props.value,
  set: value => {
    emit('change', value);
  },
});

const audio = new Audio();

// Saves when the slider is released, then plays the tone at the new volume
const onVolumeChange = event => {
  emit('volume', Number(event.target.value));
};

const playAudio = async () => {
  try {
    // Has great support https://caniuse.com/mdn-api_htmlaudioelement
    audio.src = `/audio/dashboard/${selectedValue.value}.mp3`;
    audio.volume = props.volume / 100;
    await audio.play();
  } catch (error) {
    Sentry.captureException(error);
  }
};
</script>

<template>
  <div class="flex flex-col gap-4">
    <div class="flex items-center gap-2">
      <FormSelect
        v-model="selectedValue"
        name="alertTone"
        spacing="compact"
        class="flex-grow"
        :value="selectedValue"
        :options="alertTones"
        :label="label"
      >
        <option
          v-for="tone in alertTones"
          :key="tone.label"
          :value="tone.value"
          :selected="tone.value === selectedValue"
        >
          {{ tone.label }}
        </option>
      </FormSelect>
      <button
        v-tooltip.top="
          $t('PROFILE_SETTINGS.FORM.AUDIO_NOTIFICATIONS_SECTION.PLAY')
        "
        class="border-0 shadow-sm outline-none flex justify-center items-center size-10 appearance-none rounded-xl ring-n-weak ring-1 ring-inset focus:ring-2 focus:ring-inset focus:ring-n-brand flex-shrink-0 mt-[1.75rem]"
        @click="playAudio"
      >
        <Icon icon="i-lucide-volume-2" />
      </button>
    </div>
    <label class="flex flex-col gap-2">
      <span class="text-sm font-medium text-n-slate-12">
        {{ $t('PROFILE_SETTINGS.FORM.AUDIO_NOTIFICATIONS_SECTION.VOLUME') }}
        <span class="text-n-slate-11">
          {{
            $t(
              'PROFILE_SETTINGS.FORM.AUDIO_NOTIFICATIONS_SECTION.VOLUME_VALUE',
              {
                value: volume,
              }
            )
          }}
        </span>
      </span>
      <div class="flex items-center gap-3">
        <Icon icon="i-lucide-volume-1" class="text-n-slate-11" />
        <input
          type="range"
          min="0"
          max="100"
          step="5"
          :value="volume"
          class="flex-grow accent-n-brand"
          @change="onVolumeChange"
        />
        <Icon icon="i-lucide-volume-2" class="text-n-slate-11" />
      </div>
    </label>
  </div>
</template>
