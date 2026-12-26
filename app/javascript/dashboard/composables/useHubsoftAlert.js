import { computed, ref } from 'vue';
import HubsoftAPI from 'dashboard/api/hubsoft';
import {
  SELECTED_SERVICE_ATTRIBUTE,
  isSuspended,
  phoneInRegistration,
} from 'dashboard/helper/hubsoft';

// HubSoft registrations of each open conversation, kept for the page visit so the alert
// strip and the side rail know about an alert before the agent opens the HubSoft panel
const customersByConversation = ref({});
const requests = new Map();
// Open invoices of suspended services, by service, for the strip's debt summary
const invoicesByService = ref({});

// The registration the conversation is about: the saved service's, or the only one. With
// several and none chosen it is unknown, and nothing of any of them is shown
const knownCustomer = (customers, savedServiceId) => {
  const list = customers || [];
  return (
    list.find(item =>
      item.services.some(service => service.id === savedServiceId)
    ) || (list.length === 1 ? list[0] : null)
  );
};

// The known registration's saved service alert (or every service's, while none is chosen)
// and the customer's general alert
export const alertsFromCustomers = (customers, savedServiceId) => {
  const customer = knownCustomer(customers, savedServiceId);
  if (!customer) return [];

  const saved = customer.services.find(
    service => service.id === savedServiceId
  );
  const services = saved ? [saved] : customer.services;
  return [
    ...services
      .filter(service => service.alert)
      .map(service => ({ key: `service-${service.id}`, text: service.alert })),
    ...(customer.alert ? [{ key: 'customer', text: customer.alert }] : []),
  ];
};

// The suspended service to point out: the saved one; with none saved (a new order on an
// identified registration), any suspended service of that registration
export const suspendedServiceFrom = (customers, savedServiceId) => {
  const customer = knownCustomer(customers, savedServiceId);
  if (!customer) return null;
  const saved = customer.services.find(
    service => service.id === savedServiceId
  );
  if (saved) return isSuspended(saved) ? saved : null;
  return customer.services.find(isSuspended) || null;
};

// The conversation's number is not in the known registration
export const phoneOutdatedFrom = (customers, savedServiceId, contactPhone) => {
  const customer = knownCustomer(customers, savedServiceId);
  return (
    Boolean(customer) && !phoneInRegistration(contactPhone, customer.phones)
  );
};

export function useHubsoftAlert() {
  // The panel already asked HubSoft: its answer serves the strip too
  const record = (conversationId, customers) => {
    customersByConversation.value = {
      ...customersByConversation.value,
      [conversationId]: customers,
    };
  };

  const load = conversationId => {
    if (
      customersByConversation.value[conversationId] ||
      requests.has(conversationId)
    ) {
      return;
    }
    const request = HubsoftAPI.customers({ conversationId })
      .then(response => record(conversationId, response.data.payload))
      .catch(() => record(conversationId, []))
      .finally(() => requests.delete(conversationId));
    requests.set(conversationId, request);
  };

  // The conversation's registration changed (the AI identified one by CPF): ask again
  const reload = conversationId => {
    const { [conversationId]: _previous, ...others } =
      customersByConversation.value;
    customersByConversation.value = others;
    load(conversationId);
  };

  const alertsFor = conversation =>
    computed(() => {
      const id = conversation.value?.id;
      if (!id) return [];
      const savedServiceId = Number(
        conversation.value.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE]
      );
      return alertsFromCustomers(
        customersByConversation.value[id],
        savedServiceId
      );
    });

  const suspendedFor = conversation =>
    computed(() => {
      const id = conversation.value?.id;
      if (!id) return null;
      const savedServiceId = Number(
        conversation.value.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE]
      );
      return suspendedServiceFrom(
        customersByConversation.value[id],
        savedServiceId
      );
    });

  // The conversation's registration is known (saved service's, or the only one)
  const identifiedFor = conversation =>
    computed(() => {
      const id = conversation.value?.id;
      if (!id) return false;
      const savedServiceId = Number(
        conversation.value.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE]
      );
      return Boolean(
        knownCustomer(customersByConversation.value[id], savedServiceId)
      );
    });

  const phoneOutdatedFor = conversation =>
    computed(() => {
      const id = conversation.value?.id;
      if (!id) return false;
      const savedServiceId = Number(
        conversation.value.custom_attributes?.[SELECTED_SERVICE_ATTRIBUTE]
      );
      return phoneOutdatedFrom(
        customersByConversation.value[id],
        savedServiceId,
        conversation.value.meta?.sender?.phone_number
      );
    });

  const loadInvoices = serviceId => {
    if (invoicesByService.value[serviceId]) return;
    HubsoftAPI.invoices(serviceId)
      .then(response => {
        invoicesByService.value = {
          ...invoicesByService.value,
          [serviceId]: response.data.payload,
        };
      })
      .catch(() => {});
  };

  const invoicesOf = serviceId => invoicesByService.value[serviceId] || [];

  return {
    load,
    reload,
    record,
    alertsFor,
    suspendedFor,
    phoneOutdatedFor,
    identifiedFor,
    loadInvoices,
    invoicesOf,
  };
}
