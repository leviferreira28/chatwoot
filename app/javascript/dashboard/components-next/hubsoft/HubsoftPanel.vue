<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import HubsoftAPI from 'dashboard/api/hubsoft';
import {
  SEARCH_TYPES,
  SELECTED_SERVICE_ATTRIBUTE,
  sortSelectedFirst,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';
import HubsoftService from './HubsoftService.vue';

// HubSoft customer data next to the conversation: found by the contact's CPF/CNPJ
// attribute or phone, or by a search the agent types.
const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const { t } = useI18n();
const store = useStore();
const getConversationById = useMapGetter('getConversationById');

const conversation = computed(() =>
  getConversationById.value(Number(props.conversationId))
);
// Set by the bot (n8n) or by an agent, so whoever takes over sees the right contract
const selectedServiceId = computed(() =>
  Number(conversation.value?.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE])
);

const customers = ref([]);
const isLoading = ref(false);
const errorMessage = ref('');
const searchType = ref(SEARCH_TYPES[0]);
const searchTerm = ref('');

const searchLabels = computed(() => ({
  cpf_cnpj: t('HUBSOFT.SEARCH_TYPES.CPF_CNPJ'),
  telefone: t('HUBSOFT.SEARCH_TYPES.PHONE'),
  nome_razaosocial: t('HUBSOFT.SEARCH_TYPES.NAME'),
  codigo_cliente: t('HUBSOFT.SEARCH_TYPES.CODE'),
}));

const load = async (search = {}) => {
  isLoading.value = true;
  errorMessage.value = '';
  try {
    const response = await HubsoftAPI.customers({
      conversationId: props.conversationId,
      ...search,
    });
    customers.value = response.data.payload;
  } catch (error) {
    customers.value = [];
    errorMessage.value =
      error?.response?.data?.message || t('HUBSOFT.LOAD_ERROR');
  } finally {
    isLoading.value = false;
  }
};

const selectService = async serviceId => {
  try {
    await store.dispatch('updateCustomAttributes', {
      conversationId: conversation.value.id,
      customAttributes: {
        ...conversation.value.custom_attributes,
        [SELECTED_SERVICE_ATTRIBUTE]: serviceId,
      },
    });
    useAlert(t('HUBSOFT.SERVICE_SELECTED'));
  } catch (error) {
    useAlert(t('HUBSOFT.SELECT_ERROR'));
  }
};

const searchManually = () => {
  if (!searchTerm.value.trim()) return;
  load({ busca: searchType.value, termo: searchTerm.value.trim() });
};

watch(
  () => props.conversationId,
  () => {
    searchTerm.value = '';
    load();
  },
  { immediate: true }
);
</script>

<template>
  <div class="flex flex-col gap-3 px-2 pb-2">
    <form class="flex gap-1.5" @submit.prevent="searchManually">
      <select v-model="searchType" class="!mb-0 !w-28 !py-1 text-label-small">
        <option v-for="type in SEARCH_TYPES" :key="type" :value="type">
          {{ searchLabels[type] }}
        </option>
      </select>
      <input
        v-model="searchTerm"
        type="search"
        class="!mb-0 flex-1 min-w-0 !py-1"
        :placeholder="$t('HUBSOFT.SEARCH_PLACEHOLDER')"
      />
      <Button
        type="submit"
        icon="i-lucide-search"
        :is-loading="isLoading"
        slate
        faded
        xs
      />
    </form>

    <p v-if="errorMessage" class="text-label-small text-n-ruby-11">
      {{ errorMessage }}
    </p>
    <p
      v-else-if="!isLoading && !customers.length"
      class="text-label-small text-n-slate-11"
    >
      {{ $t('HUBSOFT.NOT_FOUND') }}
    </p>

    <div
      v-for="customer in customers"
      :key="customer.id"
      class="flex flex-col gap-2"
    >
      <div class="flex flex-col">
        <span class="text-body-main text-n-slate-12">{{ customer.name }}</span>
        <span class="text-label-small text-n-slate-11">
          {{ customer.document }}
          <template v-if="customer.code">
            · {{ $t('HUBSOFT.CODE', { code: customer.code }) }}
          </template>
        </span>
        <span
          v-if="customer.alert"
          class="mt-1 px-2 py-1 rounded-md bg-n-amber-9/10 text-label-small text-n-amber-11"
        >
          {{ customer.alert }}
        </span>
      </div>
      <HubsoftService
        v-for="service in sortSelectedFirst(
          customer.services,
          selectedServiceId
        )"
        :key="service.id"
        :service="service"
        :conversation-id="conversationId"
        :is-selected="service.id === selectedServiceId"
        :start-expanded="
          service.id === selectedServiceId || customer.services.length === 1
        "
        @select="selectService(service.id)"
      />
    </div>
  </div>
</template>
