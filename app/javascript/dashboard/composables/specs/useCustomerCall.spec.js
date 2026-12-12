import { useCustomerCall } from '../useCustomerCall';

const inboxes = [
  { id: 1, name: 'Suporte', whatsapp_call_route: '5149' },
  { id: 2, name: 'Comercial', whatsapp_call_route: '' },
  { id: 3, name: 'Financeiro', whatsapp_call_route: '5150' },
];
const call = vi.fn();

vi.mock('dashboard/composables/store', () => ({
  useStore: () => ({ getters: { 'inboxes/getInboxes': inboxes } }),
}));
const settings = { value: { whatsapp_route_enabled: true } };
vi.mock('dashboard/composables/useSoftphone', () => ({
  useSoftphone: () => ({ call, settings }),
}));

describe('useCustomerCall', () => {
  beforeEach(() => call.mockClear());

  it('asks how to call when the conversation channel has a WhatsApp route', () => {
    const { requestCall, pendingOptions, choose } = useCustomerCall();

    requestCall('+5575992511474', { inboxId: 1 });

    expect(call).not.toHaveBeenCalled();
    expect(pendingOptions.value.map(option => option.number)).toEqual([
      '075992511474',
      '514975992511474',
    ]);
    choose(pendingOptions.value[1]);
    expect(call).toHaveBeenCalledWith('514975992511474', {
      conversationId: null,
    });
  });

  it('passes the conversation on, so an unanswered call is noted in it', () => {
    const { requestCall, pendingOptions, choose } = useCustomerCall();

    requestCall('+5575992511474', { inboxId: 1, conversationId: 42 });
    choose(pendingOptions.value[0]);

    expect(call).toHaveBeenCalledWith('075992511474', { conversationId: 42 });
  });

  it('leaves the cleared choice alone when the closing dialog dismisses it again', () => {
    const { requestCall, pendingOptions, choose, dismiss } = useCustomerCall();

    requestCall('+5575992511474', { inboxId: 1 });
    choose(pendingOptions.value[0]);
    const cleared = pendingOptions.value;
    dismiss();

    // A new empty list would reopen the close → dismiss loop that froze the page
    expect(pendingOptions.value).toBe(cleared);
  });

  it('dials the phone line right away when the channel has no route', () => {
    const { requestCall } = useCustomerCall();

    requestCall('+5575992511474', { inboxId: 2 });

    expect(call).toHaveBeenCalledWith('075992511474', { conversationId: null });
  });

  it('offers every routed channel outside a conversation and keeps typed numbers', () => {
    const { requestCall, pendingOptions } = useCustomerCall();

    requestCall('075992511474', { dialAsTyped: true });

    expect(pendingOptions.value.map(option => option.number)).toEqual([
      '075992511474',
      '514975992511474',
      '515075992511474',
    ]);
  });

  it('calls an extension straight away', () => {
    const { requestCall } = useCustomerCall();

    requestCall('1002', { dialAsTyped: true });

    expect(call).toHaveBeenCalledWith('1002', { conversationId: null });
  });

  it('dials the phone line when the PBX integration has the WhatsApp route off', () => {
    settings.value = { whatsapp_route_enabled: false };
    const { requestCall } = useCustomerCall();

    requestCall('+5575992511474', { inboxId: 1 });

    expect(call).toHaveBeenCalledWith('075992511474', { conversationId: null });
    settings.value = { whatsapp_route_enabled: true };
  });
});
