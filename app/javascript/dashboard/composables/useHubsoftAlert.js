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

// The registration of the saved service, otherwise the first one; its saved service's
// alert (or every service's, while none is chosen) and the customer's general alert
export const alertsFromCustomers = (customers, savedServiceId) => {
  const list = customers || [];
  const customer =
    list.find(item =>
      item.services.some(service => service.id === savedServiceId)
    ) || list[0];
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

// The suspended service to point out: the saved one, or the only one of the customer
export const suspendedServiceFrom = (customers, savedServiceId) => {
  const list = customers || [];
  const customer =
    list.find(item =>
      item.services.some(service => service.id === savedServiceId)
    ) || list[0];
  if (!customer) return null;
  const saved = customer.services.find(
    service => service.id === savedServiceId
  );
  const service =
    saved || (customer.services.length === 1 ? customer.services[0] : null);
  return service && isSuspended(service) ? service : null;
};

// The conversation's number is not in the registration: only when the registration is known
// (the saved service's, or the only one), never guessed among several
export const phoneOutdatedFrom = (customers, savedServiceId, contactPhone) => {
  const list = customers || [];
  const customer =
    list.find(item =>
      item.services.some(service => service.id === savedServiceId)
    ) || (list.length === 1 ? list[0] : null);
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
    record,
    alertsFor,
    suspendedFor,
    phoneOutdatedFor,
    loadInvoices,
    invoicesOf,
  };
}
