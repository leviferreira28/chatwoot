<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import EvolutionGoAPI from 'dashboard/api/evolutionGo';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// Hybrid mode of an official WhatsApp inbox: an unofficial inbox on the same number
// sends its messages (agents, API, n8n), while the conversations stay here.
const props = defineProps({
  inboxId: {
    type: [Number, String],
    required: true,
  },
});

const { t } = useI18n();

const isLoading = ref(true);
const isSaving = ref(false);
const isEnabled = ref(false);
const transportInboxId = ref(null);
const savedTransportInboxId = ref(null);
const options = ref([]);

const statusLabels = computed(() => ({
  connected: t('EVOLUTION_GO.STATUS.CONNECTED'),
  connecting: t('EVOLUTION_GO.STATUS.CONNECTING'),
  disconnected: t('EVOLUTION_GO.STATUS.DISCONNECTED'),
}));

const hasChanges = computed(
  () =>
    (isEnabled.value ? transportInboxId.value : null) !==
    savedTransportInboxId.value
);

const apply = data => {
  options.value = data.options;
  savedTransportInboxId.value = data.transport_inbox_id;
  transportInboxId.value = data.transport_inbox_id;
  isEnabled.value = !!data.transport_inbox_id;
};

const save = async () => {
  if (isEnabled.value && !transportInboxId.value) {
    useAlert(t('HYBRID_MODE.SELECT_REQUIRED'));
    return;
  }
  isSaving.value = true;
  try {
    const response = await EvolutionGoAPI.updateHybridMode(
      props.inboxId,
      isEnabled.value ? transportInboxId.value : null
    );
    apply(response.data);
    useAlert(t('HYBRID_MODE.SAVED'));
  } catch (error) {
    useAlert(error?.response?.data?.message || t('HYBRID_MODE.SAVE_ERROR'));
  } finally {
    isSaving.value = false;
  }
};

onMounted(async () => {
  try {
    const response = await EvolutionGoAPI.hybridMode(props.inboxId);
    apply(response.data);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <div>
    <section
      v-if="!isLoading"
      class="flex flex-col gap-4 p-4 mb-6 rounded-xl border border-n-weak bg-n-alpha-1"
    >
      <label class="flex items-start gap-3">
        <Switch v-model="isEnabled" />
        <span class="flex flex-col gap-0.5">
          <span class="text-heading-3 text-n-slate-12">
            {{ $t('HYBRID_MODE.TITLE') }}
          </span>
          <span class="text-body-main text-n-slate-11">
            {{ $t('HYBRID_MODE.DESCRIPTION') }}
          </span>
        </span>
      </label>

      <template v-if="isEnabled">
        <p v-if="!options.length" class="mb-0 text-body-main text-n-amber-11">
          {{ $t('HYBRID_MODE.NO_OPTIONS') }}
        </p>
        <label
          v-else
          class="flex flex-col gap-1 text-label-small text-n-slate-11"
        >
          {{ $t('HYBRID_MODE.TRANSPORT') }}
          <select v-model="transportInboxId" class="!mb-0">
            <option :value="null" disabled>
              {{ $t('HYBRID_MODE.SELECT_PLACEHOLDER') }}
            </option>
            <option
              v-for="option in options"
              :key="option.id"
              :value="option.id"
            >
              {{
                $t('HYBRID_MODE.OPTION', {
                  name: option.name,
                  status: statusLabels[option.status],
                })
              }}
            </option>
          </select>
        </label>
        <ul class="mb-0 ps-4 list-disc text-label-small text-n-slate-11">
          <li>{{ $t('HYBRID_MODE.NOTES.OUTGOING') }}</li>
          <li>{{ $t('HYBRID_MODE.NOTES.TEMPLATES') }}</li>
          <li>{{ $t('HYBRID_MODE.NOTES.MUTED') }}</li>
          <li>{{ $t('HYBRID_MODE.NOTES.FALLBACK') }}</li>
        </ul>
      </template>

      <div>
        <Button
          :label="$t('HYBRID_MODE.SAVE')"
          :is-loading="isSaving"
          :disabled="!hasChanges"
          sm
          @click="save"
        />
      </div>
    </section>
  </div>
</template>
