<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import HubsoftAPI from 'dashboard/api/hubsoft';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import { buildInteractivePayload } from 'dashboard/components/widgets/conversation/tools/interactiveMessage';
import Button from 'dashboard/components-next/button/Button.vue';

// Lead: someone who is not a customer yet asks whether KzNet reaches them. Coverage
// (viabilidade) is checked on HubSoft's network map by the location the customer sent
// in the conversation, typed coordinates or the address.
const props = defineProps({
  conversationId: { type: [Number, String], required: true },
});

const MODES = { LOCATION: 'location', ADDRESS: 'address' };
const ADDRESS_FIELDS = ['endereco', 'numero', 'bairro', 'cidade', 'estado'];

const { t } = useI18n();
const getConversationById = useMapGetter('getConversationById');

const mode = ref(MODES.LOCATION);
const coordinates = ref('');
const address = ref(
  Object.fromEntries(ADDRESS_FIELDS.map(field => [field, '']))
);
const result = ref(null);
const isChecking = ref(false);
const isRequesting = ref(false);

// The newest location the customer shared in the conversation
const sharedLocation = computed(() => {
  const messages =
    getConversationById.value(Number(props.conversationId))?.messages || [];
  const attachment = messages
    .flatMap(message => message.attachments || [])
    .filter(item => item.file_type === 'location' && item.coordinates_lat)
    .at(-1);
  return attachment
    ? {
        latitude: attachment.coordinates_lat,
        longitude: attachment.coordinates_long,
      }
    : null;
});

const parsedCoordinates = computed(() => {
  const [latitude, longitude] = coordinates.value
    .split(',')
    .map(part => Number.parseFloat(part.trim()));
  return Number.isNaN(latitude) || Number.isNaN(longitude)
    ? null
    : { latitude, longitude };
});

const isReady = computed(() =>
  mode.value === MODES.LOCATION
    ? parsedCoordinates.value !== null
    : ADDRESS_FIELDS.every(field => address.value[field].trim())
);

const useSharedLocation = () => {
  const { latitude, longitude } = sharedLocation.value;
  coordinates.value = `${latitude}, ${longitude}`;
};

const requestLocation = async () => {
  isRequesting.value = true;
  try {
    await ConversationToolsAPI.sendInteractive(
      props.conversationId,
      buildInteractivePayload('location_request', {
        body: t('COMPOSER_EXTRAS.LOCATION_REQUEST_TEXT'),
      })
    );
    useAlert(t('HUBSOFT.LEAD.LOCATION_REQUESTED'));
  } catch (error) {
    useAlert(error?.response?.data?.error || t('COMPOSER_EXTRAS.ERROR'));
  } finally {
    isRequesting.value = false;
  }
};

const check = async () => {
  isChecking.value = true;
  result.value = null;
  try {
    const query =
      mode.value === MODES.LOCATION
        ? parsedCoordinates.value
        : {
            address: Object.fromEntries(
              ADDRESS_FIELDS.map(field => [field, address.value[field].trim()])
            ),
          };
    const { data } = await HubsoftAPI.viability(query);
    result.value = data;
  } catch (error) {
    useAlert(error?.response?.data?.error || t('HUBSOFT.LOAD_ERROR'));
  } finally {
    isChecking.value = false;
  }
};
</script>

<template>
  <div class="flex flex-col gap-3 p-4">
    <div>
      <h3 class="text-heading-3 text-n-slate-12">
        {{ $t('HUBSOFT.LEAD.TITLE') }}
      </h3>
      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('HUBSOFT.LEAD.DESCRIPTION') }}
      </p>
    </div>
    <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
      <button
        v-for="option in Object.values(MODES)"
        :key="option"
        type="button"
        class="flex-1 py-1 rounded-md text-label-small"
        :class="
          mode === option
            ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
            : 'text-n-slate-11 hover:text-n-slate-12'
        "
        @click="mode = option"
      >
        {{ $t(`HUBSOFT.LEAD.MODES.${option.toUpperCase()}`) }}
      </button>
    </div>

    <template v-if="mode === MODES.LOCATION">
      <Button
        v-if="sharedLocation"
        :label="$t('HUBSOFT.LEAD.USE_SHARED')"
        icon="i-lucide-map-pin"
        slate
        faded
        sm
        @click="useSharedLocation"
      />
      <Button
        v-else
        :label="$t('HUBSOFT.LEAD.REQUEST_LOCATION')"
        icon="i-lucide-map-pin-plus"
        :is-loading="isRequesting"
        slate
        faded
        sm
        @click="requestLocation"
      />
      <input
        v-model="coordinates"
        class="!mb-0 !py-1 text-label-small"
        :placeholder="$t('HUBSOFT.LEAD.COORDINATES')"
      />
    </template>
    <template v-else>
      <input
        v-for="field in ADDRESS_FIELDS"
        :key="field"
        v-model="address[field]"
        class="!mb-0 !py-1 text-label-small"
        :maxlength="field === 'estado' ? 2 : 120"
        :placeholder="$t(`HUBSOFT.LEAD.ADDRESS.${field.toUpperCase()}`)"
      />
    </template>

    <Button
      :label="$t('HUBSOFT.LEAD.CHECK')"
      icon="i-lucide-radar"
      :disabled="!isReady"
      :is-loading="isChecking"
      sm
      @click="check"
    />

    <div
      v-if="result"
      class="flex flex-col gap-1.5 p-2.5 rounded-lg text-label-small"
      :class="
        result.viable
          ? 'bg-n-teal-9/10 text-n-teal-11'
          : 'bg-n-ruby-9/10 text-n-ruby-11'
      "
    >
      <span class="font-medium">
        {{
          result.viable
            ? $t('HUBSOFT.LEAD.VIABLE')
            : $t('HUBSOFT.LEAD.NOT_VIABLE')
        }}
      </span>
      <span v-for="box in result.boxes" :key="box.name" class="text-n-slate-12">
        {{ $t('HUBSOFT.LEAD.BOX', box) }}
      </span>
    </div>
  </div>
</template>
