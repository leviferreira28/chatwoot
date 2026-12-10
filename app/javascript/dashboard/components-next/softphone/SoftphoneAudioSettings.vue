<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useSoftphone } from 'dashboard/composables/useSoftphone';

// Microphone, speaker and ringtone volume of the phone, kept in this browser
const { audioInputId, audioOutputId, ringtoneVolume, listAudioDevices } =
  useSoftphone();

const { t } = useI18n();
const devices = ref([]);

const inputs = computed(() =>
  devices.value.filter(device => device.kind === 'audioinput')
);
const outputs = computed(() =>
  devices.value.filter(device => device.kind === 'audiooutput')
);
const canPickOutput =
  typeof HTMLMediaElement.prototype.setSinkId === 'function';

const labelOf = (device, index) =>
  device.label || t('SOFTPHONE.AUDIO.DEVICE', { number: index + 1 });

onMounted(async () => {
  devices.value = await listAudioDevices();
});
</script>

<template>
  <div class="flex flex-col gap-3">
    <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
      {{ $t('SOFTPHONE.AUDIO.MICROPHONE') }}
      <select v-model="audioInputId" class="!mb-0 !py-1 text-label-small">
        <option value="">{{ $t('SOFTPHONE.AUDIO.SYSTEM_DEFAULT') }}</option>
        <option
          v-for="(device, index) in inputs"
          :key="device.deviceId"
          :value="device.deviceId"
        >
          {{ labelOf(device, index) }}
        </option>
      </select>
    </label>
    <label
      v-if="canPickOutput"
      class="flex flex-col gap-1 text-label-small text-n-slate-11"
    >
      {{ $t('SOFTPHONE.AUDIO.SPEAKER') }}
      <select v-model="audioOutputId" class="!mb-0 !py-1 text-label-small">
        <option value="">{{ $t('SOFTPHONE.AUDIO.SYSTEM_DEFAULT') }}</option>
        <option
          v-for="(device, index) in outputs"
          :key="device.deviceId"
          :value="device.deviceId"
        >
          {{ labelOf(device, index) }}
        </option>
      </select>
    </label>
    <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
      {{ $t('SOFTPHONE.AUDIO.RINGTONE_VOLUME') }}
      <input
        v-model.number="ringtoneVolume"
        type="range"
        min="0"
        max="1"
        step="0.1"
        class="!mb-0"
      />
    </label>
  </div>
</template>
