<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useStore } from 'dashboard/composables/store';
import WhatsappQrAPI from 'dashboard/api/whatsappQr';
import { WHATSAPP_QR_PROVIDERS } from 'dashboard/helper/whatsappQr';
import PageHeader from '../../SettingsSubPageHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import WhatsappQrConnection from 'dashboard/components-next/whatsappQr/WhatsappQrConnection.vue';

// New unofficial WhatsApp inbox: name it, then read the QR code right here and go on to
// pick its agents.
const { t } = useI18n();
const router = useRouter();
const store = useStore();

const name = ref('');
const provider = ref(WHATSAPP_QR_PROVIDERS[0]);
const providerLabels = computed(() => ({
  evolution_go: t('WHATSAPP_QR.PROVIDERS.EVOLUTION_GO'),
  evolution_api: t('WHATSAPP_QR.PROVIDERS.EVOLUTION_API'),
  zapo: t('WHATSAPP_QR.PROVIDERS.ZAPO'),
}));
const inboxId = ref(null);
const isCreating = ref(false);

const create = async () => {
  if (!name.value.trim()) return;
  isCreating.value = true;
  try {
    const response = await WhatsappQrAPI.createInbox({
      name: name.value.trim(),
      provider: provider.value,
    });
    inboxId.value = response.data.id;
    store.dispatch('inboxes/get');
  } catch (error) {
    useAlert(error?.response?.data?.message || t('WHATSAPP_QR.CREATE_ERROR'));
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
      :header-title="$t('WHATSAPP_QR.NEW.TITLE')"
      :header-content="$t('WHATSAPP_QR.NEW.DESCRIPTION')"
    />
    <form
      v-if="!inboxId"
      class="flex flex-col gap-4 max-w-xl"
      @submit.prevent="create"
    >
      <label class="flex flex-col gap-1">
        {{ $t('WHATSAPP_QR.NEW.NAME') }}
        <input
          v-model="name"
          type="text"
          class="!mb-0"
          :placeholder="$t('WHATSAPP_QR.NEW.NAME_PLACEHOLDER')"
        />
      </label>
      <label class="flex flex-col gap-1">
        {{ $t('WHATSAPP_QR.NEW.ENGINE') }}
        <select v-model="provider" class="!mb-0">
          <option
            v-for="option in WHATSAPP_QR_PROVIDERS"
            :key="option"
            :value="option"
          >
            {{ providerLabels[option] }}
          </option>
        </select>
        <span class="text-label-small text-n-slate-11">
          {{ $t('WHATSAPP_QR.NEW.ENGINE_HINT') }}
        </span>
      </label>
      <div>
        <Button
          type="submit"
          :label="$t('WHATSAPP_QR.NEW.SUBMIT')"
          :is-loading="isCreating"
          :disabled="!name.trim()"
        />
      </div>
    </form>
    <div v-else class="flex flex-col max-w-xl">
      <WhatsappQrConnection :inbox-id="inboxId" />
      <div>
        <Button :label="$t('WHATSAPP_QR.NEW.NEXT')" @click="goToAgents" />
      </div>
    </div>
  </div>
</template>
