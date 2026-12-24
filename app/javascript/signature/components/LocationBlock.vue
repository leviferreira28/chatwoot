<script setup>
import { computed, onMounted, ref } from 'vue';
import { LOCATION_TIMEOUT_MS, platform } from '../constants';

// The location the contract requires: a button asks the browser (its own prompt, or on Android
// Chrome the prompt to turn the phone's location on). No site can open the phone settings, so
// when the permission is blocked or the location is off it shows the steps for this phone and a
// button to check again. v-model: { latitude, longitude, accuracy } once known.
const model = defineModel({ type: Object, default: null });

const state = ref('idle');

const steps = computed(() => {
  const kind = state.value === 'denied' ? 'DENIED' : 'OFF';
  return `SIGNATURE.STEPS_${platform()}_${kind}`;
});

const ask = () => {
  if (!navigator.geolocation) {
    state.value = 'unsupported';
    return;
  }
  state.value = 'checking';
  navigator.geolocation.getCurrentPosition(
    ({ coords }) => {
      model.value = {
        latitude: coords.latitude,
        longitude: coords.longitude,
        accuracy: coords.accuracy,
      };
      state.value = 'on';
    },
    error => {
      const states = { 1: 'denied', 2: 'off', 3: 'slow' };
      state.value = states[error.code] || 'off';
    },
    { enableHighAccuracy: true, timeout: LOCATION_TIMEOUT_MS, maximumAge: 0 }
  );
};

// Already allowed before: no need to tap, the position comes right away
onMounted(async () => {
  if (model.value) {
    state.value = 'on';
    return;
  }
  try {
    const permission = await navigator.permissions?.query({
      name: 'geolocation',
    });
    if (permission?.state === 'granted') ask();
  } catch (error) {
    // Browsers without the Permissions API wait for the tap
  }
});
</script>

<template>
  <section
    class="flex flex-col gap-3 p-4 rounded-2xl outline outline-1"
    :class="
      state === 'on'
        ? 'outline-kzsign/40 bg-kzsign-soft'
        : 'outline-n-weak bg-n-solid-2'
    "
  >
    <div class="flex items-center gap-3">
      <span
        class="size-6 shrink-0"
        :class="
          state === 'on'
            ? 'i-lucide-map-pin-check text-kzsign dark:text-kzsign-dark'
            : 'i-lucide-map-pin text-n-slate-11'
        "
      />
      <div class="flex flex-col">
        <span class="text-body-main font-medium text-n-slate-12">
          {{
            state === 'on'
              ? $t('SIGNATURE.LOCATION_ON')
              : $t('SIGNATURE.LOCATION_TITLE')
          }}
        </span>
        <span class="text-label-small text-n-slate-11">
          {{ $t('SIGNATURE.LOCATION_WHY') }}
        </span>
      </div>
    </div>

    <template v-if="state !== 'on'">
      <p
        v-if="state === 'denied' || state === 'off'"
        class="mb-0 text-label-small text-n-slate-12"
      >
        {{
          state === 'denied'
            ? $t('SIGNATURE.LOCATION_DENIED')
            : $t('SIGNATURE.LOCATION_OFF')
        }}
      </p>
      <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
      <ol
        v-if="state === 'denied' || state === 'off'"
        class="flex flex-col gap-1 ps-5 mb-0 list-decimal text-label-small text-n-slate-11"
      >
        <li v-for="line in $t(steps).split('\n')" :key="line">{{ line }}</li>
      </ol>
      <p v-if="state === 'slow'" class="mb-0 text-label-small text-n-slate-12">
        {{ $t('SIGNATURE.LOCATION_SLOW') }}
      </p>
      <p
        v-if="state === 'unsupported'"
        class="mb-0 text-label-small text-n-ruby-11"
      >
        {{ $t('SIGNATURE.LOCATION_UNSUPPORTED') }}
      </p>
      <button
        v-if="state !== 'unsupported'"
        type="button"
        class="flex items-center justify-center gap-2 w-full py-3 rounded-xl text-body-main font-medium text-white bg-kzsign disabled:opacity-60"
        :disabled="state === 'checking'"
        @click="ask"
      >
        <span
          v-if="state === 'checking'"
          class="i-lucide-loader-circle size-5 animate-spin"
        />
        <span v-else class="i-lucide-locate-fixed size-5" />
        {{
          state === 'checking'
            ? $t('SIGNATURE.LOCATION_CHECKING')
            : state === 'idle'
              ? $t('SIGNATURE.LOCATION_BUTTON')
              : $t('SIGNATURE.LOCATION_RETRY')
        }}
      </button>
    </template>
  </section>
</template>
