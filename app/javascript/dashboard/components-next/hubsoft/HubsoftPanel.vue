<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useStore, useMapGetter } from 'dashboard/composables/store';
import HubsoftAPI from 'dashboard/api/hubsoft';
import { copyTextToClipboard } from 'shared/helpers/clipboard';
import {
  HUBSOFT_SECTIONS,
  SEARCH_TYPES,
  SELECTED_SERVICE_ATTRIBUTE,
  DOCUMENT_ATTRIBUTE,
  formatCurrency,
  phoneInRegistration,
  planSpeeds,
  serviceOptionLabel,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';
import HubsoftInvoices from './HubsoftInvoices.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import HubsoftSupport from './HubsoftSupport.vue';
import HubsoftConnection from './HubsoftConnection.vue';
import HubsoftPaidInvoices from './HubsoftPaidInvoices.vue';
import HubsoftIdentity from './HubsoftIdentity.vue';
import HubsoftAlerts from './HubsoftAlerts.vue';
import { useHubsoftAlert } from 'dashboard/composables/useHubsoftAlert';

// HubSoft data next to the conversation, one section per tab of the side bar
// (customer, finance, support, network). The customer is looked up once per
// conversation and shared by the sections. The service comes from the conversation
// attribute hubsoft_servico_id (set by n8n or an agent) and can be switched at any time.
const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
  section: {
    type: String,
    default: HUBSOFT_SECTIONS.CUSTOMER,
  },
});

const { t } = useI18n();

// Full name and CPF/CNPJ copy with one click, to paste in other systems
const copyValue = async value => {
  await copyTextToClipboard(value);
  useAlert(t('HUBSOFT.COPIED'));
};
const store = useStore();
const getConversationById = useMapGetter('getConversationById');

const customers = ref([]);
const { record: recordAlerts } = useHubsoftAlert();
// null while a number with more than one registration has none chosen: nothing is picked for
// the agent, so no action lands on the wrong registration
const customerIndex = ref(null);
const isLoading = ref(false);
const errorMessage = ref('');
const searchType = ref(SEARCH_TYPES[0]);
const searchTerm = ref('');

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

const sectionTitles = computed(() => ({
  [HUBSOFT_SECTIONS.CUSTOMER]: t('HUBSOFT.SECTIONS.CUSTOMER'),
  [HUBSOFT_SECTIONS.FINANCE]: t('HUBSOFT.SECTIONS.FINANCE'),
  [HUBSOFT_SECTIONS.SUPPORT]: t('HUBSOFT.SECTIONS.SUPPORT'),
  [HUBSOFT_SECTIONS.NETWORK]: t('HUBSOFT.SECTIONS.NETWORK'),
}));

const isCustomerSection = computed(
  () => props.section === HUBSOFT_SECTIONS.CUSTOMER
);
const customer = computed(() =>
  customerIndex.value === null ? null : customers.value[customerIndex.value]
);
const services = computed(() => customer.value?.services || []);
const isServiceSaved = computed(() =>
  services.value.some(service => service.id === savedServiceId.value)
);
// The saved service when it belongs to this customer, or the only one; with more than one
// and none saved, the agent picks it
const currentService = computed(
  () =>
    services.value.find(service => service.id === savedServiceId.value) ||
    (services.value.length === 1 ? services.value[0] : null)
);

// With more than one registration on the number, the one of the saved service
const savedCustomerIndex = () =>
  customers.value.findIndex(item =>
    item.services.some(service => service.id === savedServiceId.value)
  );

const load = async (search = {}, isContactLookup = !search.termo) => {
  isLoading.value = true;
  errorMessage.value = '';
  try {
    const response = await HubsoftAPI.customers({
      conversationId: props.conversationId,
      ...search,
    });
    customers.value = response.data.payload;
    // The conversation's own lookup also feeds the alert strip; a manual search may be
    // someone else, so it doesn't
    if (isContactLookup) recordAlerts(props.conversationId, customers.value);
    const saved = savedCustomerIndex();
    if (saved >= 0) customerIndex.value = saved;
    else customerIndex.value = customers.value.length === 1 ? 0 : null;
  } catch (error) {
    customers.value = [];
    errorMessage.value =
      error?.response?.data?.error ||
      error?.response?.data?.message ||
      t('HUBSOFT.LOAD_ERROR');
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

// The contact's own number, always by phone (the server sends it to HubSoft as area code +
// number, with and without the ninth digit), even when the conversation has a service or
// CPF that the automatic lookup would use first
const contactPhone = computed(
  () => conversation.value?.meta?.sender?.phone_number || ''
);
// The conversation's number is not among the registration's phones: possibly outdated
const isPhoneOutdated = computed(
  () =>
    Boolean(customer.value) &&
    !phoneInRegistration(contactPhone.value, customer.value.phones)
);

const searchByPhone = () => {
  searchTerm.value = '';
  load({ busca: 'telefone', termo: contactPhone.value }, true);
};

const searchManually = () => {
  if (!searchTerm.value.trim()) return;
  load({ busca: searchType.value, termo: searchTerm.value.trim() });
};

// The AI identified the registration by CPF (a new order has no service): open it, unless
// the agent is looking at a search of their own
watch(
  () => [
    props.conversationId,
    conversation.value?.custom_attributes?.[DOCUMENT_ATTRIBUTE],
  ],
  ([id, document], [previousId, previousDocument]) => {
    if (
      id === previousId &&
      document !== previousDocument &&
      !searchTerm.value
    ) {
      load();
    }
  }
);

// The AI agent (or a colleague) chose a service: open its registration
watch(savedServiceId, () => {
  const index = savedCustomerIndex();
  if (index >= 0) customerIndex.value = index;
});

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
  <div class="flex flex-col gap-3 p-3">
    <div class="flex items-center justify-between gap-2">
      <h3 class="text-heading-3 text-n-slate-12">
        {{ sectionTitles[section] }}
      </h3>
      <Button
        v-tooltip.top="$t('HUBSOFT.RELOAD')"
        icon="i-lucide-refresh-cw"
        :is-loading="isLoading"
        slate
        ghost
        xs
        @click="load()"
      />
    </div>

    <form
      v-if="isCustomerSection"
      class="flex gap-1.5"
      @submit.prevent="searchManually"
    >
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
      <Button
        v-tooltip.top="
          $t('HUBSOFT.SEARCH_BY_PHONE', { phone: contactPhone || '—' })
        "
        type="button"
        icon="i-lucide-phone"
        :disabled="!contactPhone || isLoading"
        slate
        faded
        xs
        @click="searchByPhone"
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
      v-if="customers.length > 1 && !customer"
      class="flex flex-col gap-2 p-2.5 rounded-lg border border-n-amber-6 bg-n-amber-2"
    >
      <span class="text-label-small text-n-amber-11">
        {{ $t('HUBSOFT.CHOOSE_CUSTOMER', { count: customers.length }) }}
      </span>
      <select
        v-model.number="customerIndex"
        :aria-label="$t('HUBSOFT.CUSTOMER')"
        class="!mb-0 !py-1 text-label-small"
      >
        <option :value="null" disabled>
          {{ $t('HUBSOFT.CHOOSE_CUSTOMER_PLACEHOLDER') }}
        </option>
        <option
          v-for="(item, index) in customers"
          :key="item.id"
          :value="index"
        >
          {{ $t('HUBSOFT.CUSTOMER_OPTION', item) }}
        </option>
      </select>
    </div>

    <template v-if="customer">
      <div
        class="flex flex-col gap-2 p-2.5 rounded-lg border border-n-weak bg-n-alpha-1"
      >
        <div class="flex items-center justify-between gap-2">
          <span
            class="flex items-center gap-1 text-label-small text-n-slate-11"
          >
            {{ $t('HUBSOFT.IDENTIFIED_CUSTOMER') }}
            <HelpTip :text="$t('HELP_TIP.CUSTOMER')" />
          </span>
          <span
            v-if="isServiceSaved"
            class="px-1.5 py-0.5 rounded bg-n-brand/10 text-n-brand text-label-small"
          >
            {{ $t('HUBSOFT.SELECTED_SERVICE') }}
          </span>
        </div>
        <span
          v-if="customers.length > 1"
          class="text-label-small text-n-amber-11"
        >
          {{ $t('HUBSOFT.MANY_CUSTOMERS', { count: customers.length }) }}
        </span>
        <select
          v-if="customers.length > 1"
          v-model.number="customerIndex"
          :aria-label="$t('HUBSOFT.CUSTOMER')"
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
        <p
          v-if="isPhoneOutdated"
          class="flex items-start gap-1.5 m-0 text-label-small text-n-amber-11"
        >
          <span class="i-lucide-phone-off size-3.5 mt-0.5 shrink-0" />
          {{ $t('HUBSOFT.PHONE_OUTDATED', { phone: contactPhone }) }}
        </p>
        <div class="flex flex-col items-start">
          <button
            v-if="customer.name"
            v-tooltip.top="$t('HUBSOFT.COPY_NAME')"
            type="button"
            class="group flex items-center gap-1.5 text-start text-body-main text-n-slate-12 hover:text-n-brand"
            @click="copyValue(customer.name)"
          >
            {{ customer.name }}
            <span
              class="i-lucide-copy size-3 shrink-0 text-n-slate-10 group-hover:text-n-brand"
            />
          </button>
          <button
            v-if="customer.document"
            v-tooltip.top="$t('HUBSOFT.COPY_DOCUMENT')"
            type="button"
            class="group flex items-center gap-1.5 text-label-small text-n-slate-11 hover:text-n-brand"
            @click="copyValue(customer.document)"
          >
            {{ customer.document }}
            <span
              class="i-lucide-copy size-3 shrink-0 text-n-slate-10 group-hover:text-n-brand"
            />
          </button>
        </div>

        <p v-if="!services.length" class="text-label-small text-n-slate-11">
          {{ $t('HUBSOFT.NO_SERVICES') }}
        </p>
        <template v-else>
          <span v-if="!currentService" class="text-label-small text-n-amber-11">
            {{ $t('HUBSOFT.CHOOSE_SERVICE', { count: services.length }) }}
          </span>
          <select
            :value="currentService?.id ?? ''"
            :aria-label="$t('HUBSOFT.SERVICE')"
            class="!mb-0 !py-1 text-label-small"
            @change="selectService(Number($event.target.value))"
          >
            <option v-if="!currentService" value="" disabled>
              {{ $t('HUBSOFT.CHOOSE_SERVICE_PLACEHOLDER') }}
            </option>
            <option
              v-for="service in services"
              :key="service.id"
              :value="service.id"
            >
              {{ serviceOptionLabel(service) }}
            </option>
          </select>
          <Button
            v-if="!isServiceSaved && currentService"
            :label="$t('HUBSOFT.SELECT_SERVICE')"
            icon="i-lucide-check"
            xs
            class="self-start"
            @click="selectService(currentService.id)"
          />
        </template>
      </div>

      <template v-if="isCustomerSection">
        <dl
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
          <template v-if="currentService">
            <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.PLAN') }}</dt>
            <dd class="text-n-slate-12">
              {{ currentService.plan }}
              <span
                v-if="planSpeeds(currentService)"
                class="block text-label-small text-n-slate-11"
              >
                {{ planSpeeds(currentService) }}
              </span>
            </dd>
            <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.STATUS') }}</dt>
            <dd class="text-n-slate-12">{{ currentService.status }}</dd>
            <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.ADDRESS') }}</dt>
            <dd class="text-n-slate-12">{{ currentService.address }}</dd>
            <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.PACKAGES') }}</dt>
            <dd class="text-n-slate-12">
              <ul
                v-if="currentService.packages?.length"
                class="flex flex-col gap-0.5 m-0 p-0 list-none"
              >
                <li
                  v-for="(item, index) in currentService.packages"
                  :key="index"
                  class="flex justify-between gap-2"
                >
                  <span>{{ item.name }}</span>
                  <span class="text-n-slate-11 tabular-nums">
                    {{ formatCurrency(item.price) }}
                  </span>
                </li>
              </ul>
              <span v-else class="text-n-slate-11">
                {{ $t('HUBSOFT.NO_PACKAGES') }}
              </span>
            </dd>
          </template>
        </dl>
        <HubsoftAlerts
          :customer-alert="customer.alert || ''"
          :service-alert="currentService?.alert || ''"
        />
        <HubsoftIdentity :key="customer.id" :identity="customer.identity" />
      </template>

      <template v-else-if="currentService">
        <template v-if="section === HUBSOFT_SECTIONS.FINANCE">
          <HubsoftInvoices
            :service="currentService"
            :conversation-id="conversationId"
          />
          <HubsoftPaidInvoices :service-id="currentService.id" />
        </template>
        <template v-else-if="section === HUBSOFT_SECTIONS.SUPPORT">
          <HubsoftAlerts
            :customer-alert="customer.alert || ''"
            :service-alert="currentService.alert || ''"
          />
          <HubsoftSupport
            :service="currentService"
            :conversation-id="conversationId"
            :customer-phones="customer.phones"
            :has-many-services="services.length > 1 && isServiceSaved"
          />
        </template>
        <HubsoftConnection
          v-else-if="section === HUBSOFT_SECTIONS.NETWORK"
          :key="currentService.id"
          :service="currentService"
          :conversation-id="conversationId"
        />
      </template>
    </template>
  </div>
</template>
