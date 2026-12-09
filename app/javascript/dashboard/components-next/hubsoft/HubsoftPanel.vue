<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import HubsoftAPI from 'dashboard/api/hubsoft';
import {
  SEARCH_TYPES,
  SELECTED_SERVICE_ATTRIBUTE,
  serviceOptionLabel,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';
import HubsoftServiceDetails from './HubsoftServiceDetails.vue';

// HubSoft data next to the conversation, in two tabs: the customer's record and the
// service being handled. The service comes from the conversation attribute
// hubsoft_servico_id (set by n8n or an agent) and can be switched at any time.
const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
});

const TABS = { CUSTOMER: 'customer', SERVICE: 'service' };

const { t } = useI18n();
const store = useStore();
const getConversationById = useMapGetter('getConversationById');

const customers = ref([]);
const customerIndex = ref(0);
const isLoading = ref(false);
const errorMessage = ref('');
const searchType = ref(SEARCH_TYPES[0]);
const searchTerm = ref('');
const activeTab = ref(TABS.SERVICE);

const conversation = computed(() =>
  getConversationById.value(Number(props.conversationId))
);
const savedServiceId = computed(() =>
  Number(conversation.value?.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE])
);

const searchLabels = computed(() => ({
  cpf_cnpj: t('HUBSOFT.SEARCH_TYPES.CPF_CNPJ'),
  telefone: t('HUBSOFT.SEARCH_TYPES.PHONE'),
  nome_razaosocial: t('HUBSOFT.SEARCH_TYPES.NAME'),
  codigo_cliente: t('HUBSOFT.SEARCH_TYPES.CODE'),
}));

const customer = computed(() => customers.value[customerIndex.value]);
const services = computed(() => customer.value?.services || []);
const isServiceSaved = computed(() =>
  services.value.some(service => service.id === savedServiceId.value)
);
// The saved service when it belongs to this customer, otherwise the first one
const currentService = computed(
  () =>
    services.value.find(service => service.id === savedServiceId.value) ||
    services.value[0]
);

const load = async (search = {}) => {
  isLoading.value = true;
  errorMessage.value = '';
  try {
    const response = await HubsoftAPI.customers({
      conversationId: props.conversationId,
      ...search,
    });
    customers.value = response.data.payload;
    customerIndex.value = 0;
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
    activeTab.value = TABS.SERVICE;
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
      v-else-if="!isLoading && !customer"
      class="text-label-small text-n-slate-11"
    >
      {{ $t('HUBSOFT.NOT_FOUND') }}
    </p>

    <template v-if="customer">
      <select
        v-if="customers.length > 1"
        v-model.number="customerIndex"
        class="!mb-0 !py-1 text-label-small"
      >
        <option
          v-for="(item, index) in customers"
          :key="item.id"
          :value="index"
        >
          {{ $t('HUBSOFT.CUSTOMER_OPTION', item) }}
        </option>
      </select>

      <div class="flex flex-col">
        <span class="text-body-main text-n-slate-12">{{ customer.name }}</span>
        <span class="text-label-small text-n-slate-11">
          {{ customer.document }}
        </span>
      </div>

      <div class="flex gap-1 p-0.5 rounded-lg bg-n-alpha-2">
        <button
          v-for="tab in [TABS.CUSTOMER, TABS.SERVICE]"
          :key="tab"
          type="button"
          class="flex-1 py-1 rounded-md text-label-small"
          :class="
            activeTab === tab
              ? 'bg-n-surface-1 text-n-slate-12 shadow-sm'
              : 'text-n-slate-11 hover:text-n-slate-12'
          "
          @click="activeTab = tab"
        >
          {{
            tab === TABS.CUSTOMER
              ? $t('HUBSOFT.TAB_CUSTOMER')
              : $t('HUBSOFT.TAB_SERVICE')
          }}
        </button>
      </div>

      <dl
        v-if="activeTab === TABS.CUSTOMER"
        class="grid grid-cols-[auto_1fr] gap-x-3 gap-y-1.5 text-label-small"
      >
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.DOCUMENT') }}</dt>
        <dd class="text-n-slate-12">{{ customer.document }}</dd>
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.CODE') }}</dt>
        <dd class="text-n-slate-12">{{ customer.code }}</dd>
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.PHONES') }}</dt>
        <dd class="text-n-slate-12">{{ customer.phones.join(', ') }}</dd>
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.EMAIL') }}</dt>
        <dd class="text-n-slate-12 break-all">{{ customer.email }}</dd>
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.SERVICES') }}</dt>
        <dd class="text-n-slate-12">{{ services.length }}</dd>
        <dd
          v-if="customer.alert"
          class="col-span-2 mt-1 px-2 py-1 rounded-md bg-n-amber-9/10 text-n-amber-11"
        >
          {{ customer.alert }}
        </dd>
      </dl>

      <template v-else>
        <p v-if="!services.length" class="text-label-small text-n-slate-11">
          {{ $t('HUBSOFT.NO_SERVICES') }}
        </p>
        <template v-else>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            <span class="flex items-center justify-between gap-2">
              {{ $t('HUBSOFT.SERVICE') }}
              <span
                v-if="isServiceSaved"
                class="px-1.5 py-0.5 rounded bg-n-brand/10 text-n-brand"
              >
                {{ $t('HUBSOFT.SELECTED_SERVICE') }}
              </span>
            </span>
            <select
              :value="currentService.id"
              class="!mb-0 !py-1 text-label-small"
              @change="selectService(Number($event.target.value))"
            >
              <option
                v-for="service in services"
                :key="service.id"
                :value="service.id"
              >
                {{ serviceOptionLabel(service) }}
              </option>
            </select>
          </label>
          <Button
            v-if="!isServiceSaved"
            :label="$t('HUBSOFT.SELECT_SERVICE')"
            icon="i-lucide-check"
            xs
            class="self-start"
            @click="selectService(currentService.id)"
          />
          <HubsoftServiceDetails
            :service="currentService"
            :conversation-id="conversationId"
          />
        </template>
      </template>
    </template>
  </div>
</template>
