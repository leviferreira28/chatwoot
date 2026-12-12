<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import Button from 'dashboard/components-next/button/Button.vue';

// Store addresses agents send to customers from the reply box ⋮ ("Enviar localização da
// loja"). The coordinates can be pasted from Google Maps as "-12.97, -38.50".
const MAX_STORES = 20;

const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const stores = ref([]);
const isSaving = ref(false);

const toRow = store => ({
  name: store.name || '',
  address: store.address || '',
  coordinates:
    store.latitude !== undefined ? `${store.latitude}, ${store.longitude}` : '',
});
const load = account => {
  stores.value = (account?.settings?.store_locations || []).map(toRow);
};
load(currentAccount.value);
watch(currentAccount, load);

const parseCoordinates = text => {
  const [latitude, longitude] = text
    .split(',')
    .map(part => Number.parseFloat(part.trim()));
  const valid =
    Math.abs(latitude) <= 90 &&
    Math.abs(longitude) <= 180 &&
    !Number.isNaN(latitude) &&
    !Number.isNaN(longitude);
  return valid ? { latitude, longitude } : null;
};

const isRowValid = row =>
  row.name.trim() && parseCoordinates(row.coordinates) !== null;
const canSave = computed(() => stores.value.every(isRowValid));

const addStore = () => {
  stores.value.push({ name: '', address: '', coordinates: '' });
};
const removeStore = index => {
  stores.value.splice(index, 1);
};

const save = async () => {
  isSaving.value = true;
  try {
    await updateAccount(
      {
        store_locations: stores.value.map(row => ({
          name: row.name.trim(),
          address: row.address.trim(),
          ...parseCoordinates(row.coordinates),
        })),
      },
      { silent: true }
    );
    useAlert(t('STANDARD_MESSAGES.STORES.SAVED'));
  } catch (error) {
    useAlert(t('STANDARD_MESSAGES.STORES.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div
    class="flex flex-col gap-3 px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
  >
    <div>
      <h3 class="text-heading-2 text-n-slate-12">
        {{ $t('STANDARD_MESSAGES.STORES.TITLE') }}
      </h3>
      <p class="mb-0 text-body-para text-n-slate-11">
        {{ $t('STANDARD_MESSAGES.STORES.NOTE') }}
      </p>
    </div>
    <div
      v-for="(store, index) in stores"
      :key="index"
      class="grid grid-cols-1 md:grid-cols-[1fr_1.5fr_1fr_auto] gap-2 items-start"
    >
      <input
        v-model="store.name"
        class="!mb-0"
        maxlength="100"
        :placeholder="$t('STANDARD_MESSAGES.STORES.NAME')"
      />
      <input
        v-model="store.address"
        class="!mb-0"
        maxlength="200"
        :placeholder="$t('STANDARD_MESSAGES.STORES.ADDRESS')"
      />
      <input
        v-model="store.coordinates"
        class="!mb-0"
        :class="
          store.coordinates && !isRowValid(store) ? '!border-n-ruby-9' : ''
        "
        :placeholder="$t('STANDARD_MESSAGES.STORES.COORDINATES')"
      />
      <Button
        icon="i-lucide-trash-2"
        color="ruby"
        variant="ghost"
        size="sm"
        :aria-label="$t('STANDARD_MESSAGES.STORES.REMOVE')"
        @click="removeStore(index)"
      />
    </div>
    <div class="flex items-center gap-2">
      <Button
        v-if="stores.length < MAX_STORES"
        :label="$t('STANDARD_MESSAGES.STORES.ADD')"
        icon="i-lucide-plus"
        variant="faded"
        color="slate"
        size="sm"
        @click="addStore"
      />
      <Button
        :label="$t('STANDARD_MESSAGES.SAVE')"
        size="sm"
        :disabled="!canSave"
        :is-loading="isSaving"
        @click="save"
      />
    </div>
  </div>
</template>
