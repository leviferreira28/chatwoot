import { ref } from 'vue';
import { useStore } from 'dashboard/composables/store';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { customerCallOptionsByChannel } from 'dashboard/helper/softphone';

// Every call to a customer goes through here. When the PBX integration calls customers'
// WhatsApp and a channel has its route, the agent first picks how to call (the phone line
// or WhatsApp of that channel); otherwise it dials the phone line right away. The choice is shown
// by CustomerCallDialog, mounted once in the dashboard.
const CUSTOMER_NUMBER_MIN_DIGITS = 10;

const pendingOptions = ref([]);
const pendingPhone = ref('');
// The conversation the pending call is about, kept until the agent picks how to call
let pendingConversationId = null;

export function useCustomerCall() {
  const store = useStore();
  const { call, settings } = useSoftphone();

  // The conversation's channel when there is one, otherwise every channel with a route
  const routedChannels = inboxId =>
    (settings.value?.whatsapp_route_enabled
      ? store.getters['inboxes/getInboxes']
      : []
    )
      .filter(inbox => inbox.whatsapp_call_route)
      .filter(inbox => !inboxId || inbox.id === inboxId)
      .map(inbox => ({
        id: inbox.id,
        name: inbox.name,
        route: inbox.whatsapp_call_route,
      }));

  const callOptions = (
    rawNumber,
    { inboxId = null, dialAsTyped = false } = {}
  ) => {
    const digits = String(rawNumber || '')
      .replace(/\D/g, '')
      .replace(/^0+/, '');
    const channels =
      digits.length >= CUSTOMER_NUMBER_MIN_DIGITS
        ? routedChannels(inboxId)
        : [];
    return customerCallOptionsByChannel(rawNumber, channels, { dialAsTyped });
  };

  const requestCall = (rawNumber, options = {}) => {
    const choices = callOptions(rawNumber, options).filter(
      option => option.number
    );
    if (!choices.length) return;
    const conversationId = options.conversationId || null;
    if (choices.length === 1) {
      call(choices[0].number, { conversationId });
      return;
    }
    pendingConversationId = conversationId;
    pendingPhone.value = rawNumber;
    pendingOptions.value = choices;
  };

  // Closing the dialog calls dismiss again; clearing an empty list would hand the dialog
  // a new array, close it again and loop forever, freezing the page
  const dismiss = () => {
    if (pendingOptions.value.length) pendingOptions.value = [];
  };

  const choose = option => {
    const conversationId = pendingConversationId;
    dismiss();
    call(option.number, { conversationId });
  };

  return {
    pendingOptions,
    pendingPhone,
    callOptions,
    requestCall,
    choose,
    dismiss,
  };
}
