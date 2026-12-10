<script setup>
import { ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import EvolutionGoAPI from 'dashboard/api/evolutionGo';
import PageHeader from '../../SettingsSubPageHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import EvolutionGoConnection from 'dashboard/components-next/evolutionGo/EvolutionGoConnection.vue';

// New unofficial WhatsApp inbox: name it, then read the QR code right here and go on to
// pick its agents.
const { t } = useI18n();
const router = useRouter();
const store = useStore();

const name = ref('');
const inboxId = ref(null);
const isCreating = ref(false);

const create = async () => {
  if (!name.value.trim()) return;
  isCreating.value = true;
  try {
    const response = await EvolutionGoAPI.createInbox(name.value.trim());
    inboxId.value = response.data.id;
    store.dispatch('inboxes/get');
  } catch (error) {
    useAlert(error?.response?.data?.message || t('EVOLUTION_GO.CREATE_ERROR'));
  } finally {
    isCreating.value = false;
  }
};

const goToAgents = () => {
  router.replace({
    name: 'settings_inboxes_add_agents',
    params: { page: 'new', inbox_id: inboxId.value },
  });
};
</script>

<template>
  <div class="h-full w-full p-6 col-span-6">
    <PageHeader
      :header-title="$t('EVOLUTION_GO.NEW.TITLE')"
      :header-content="$t('EVOLUTION_GO.NEW.DESCRIPTION')"
    />
    <form
      v-if="!inboxId"
      class="flex flex-col gap-4 max-w-xl"
      @submit.prevent="create"
    >
      <label class="flex flex-col gap-1">
        {{ $t('EVOLUTION_GO.NEW.NAME') }}
        <input
          v-model="name"
          type="text"
          class="!mb-0"
          :placeholder="$t('EVOLUTION_GO.NEW.NAME_PLACEHOLDER')"
        />
      </label>
      <div>
        <Button
          type="submit"
          :label="$t('EVOLUTION_GO.NEW.SUBMIT')"
          :is-loading="isCreating"
          :disabled="!name.trim()"
        />
      </div>
    </form>
    <div v-else class="flex flex-col max-w-xl">
      <EvolutionGoConnection :inbox-id="inboxId" />
      <div>
        <Button :label="$t('EVOLUTION_GO.NEW.NEXT')" @click="goToAgents" />
      </div>
    </div>
  </div>
</template>
