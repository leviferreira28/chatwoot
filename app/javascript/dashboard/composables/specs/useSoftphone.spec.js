import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { CONSULT_STATES } from 'dashboard/helper/softphone';

const sessions = [];

const createSession = (target = '') => {
  const handlers = {};
  const session = {
    target,
    ended: false,
    held: false,
    on: (event, handler) => {
      handlers[event] = [...(handlers[event] || []), handler];
    },
    emit: (event, data) => (handlers[event] || []).forEach(h => h(data)),
    isEnded: () => session.ended,
    terminate: vi.fn(() => {
      session.ended = true;
      session.emit('ended');
    }),
    hold: vi.fn(() => {
      session.held = true;
    }),
    unhold: vi.fn(() => {
      session.held = false;
    }),
    refer: vi.fn(() => {
      const subscriber = createSession();
      session.referSubscriber = subscriber;
      return subscriber;
    }),
    remote_identity: { uri: `sip:${target}@pbx` },
    connection: { addEventListener: vi.fn(), getReceivers: () => [] },
  };
  return session;
};

vi.mock('jssip', () => ({
  default: {
    WebSocketInterface: vi.fn(),
    UA: vi.fn(() => ({
      on: vi.fn(),
      start: vi.fn(),
      stop: vi.fn(),
      call: vi.fn(uri => {
        const session = createSession(uri.split(':')[1].split('@')[0]);
        sessions.push(session);
        return session;
      }),
    })),
  },
}));

vi.mock('dashboard/api/sipCredential', () => ({
  default: {
    show: vi.fn(() =>
      Promise.resolve({
        data: {
          configured: true,
          websocket_url: 'wss://pbx/ws',
          sip_domain: 'pbx',
          sip_username: 'tenant_100_wss',
          sip_password: 'secret',
          dial_strip_prefix: '55',
        },
      })
    ),
  },
}));
vi.mock('dashboard/api/callLogs', () => ({
  default: { log: vi.fn(() => Promise.resolve()) },
}));
vi.mock('dashboard/api/contacts', () => ({
  default: { search: vi.fn(() => Promise.resolve({ data: { payload: [] } })) },
}));

describe('useSoftphone attended transfer', () => {
  beforeEach(async () => {
    sessions.length = 0;
    window.HTMLMediaElement.prototype.pause = vi.fn();
    window.HTMLMediaElement.prototype.play = vi.fn(() => Promise.resolve());
    await useSoftphone().start();
  });

  const startCustomerCall = phone => {
    const phoneApi = useSoftphone();
    phoneApi.call(phone);
    const customer = sessions[0];
    customer.emit('confirmed');
    return { phoneApi, customer };
  };

  it('holds the customer, talks to the colleague and hands the call over', () => {
    const { phoneApi, customer } = startCustomerCall('+5575999990000');
    expect(customer.target).toBe('75999990000');

    phoneApi.startConsult('101');
    const colleague = sessions[1];
    expect(customer.hold).toHaveBeenCalled();
    expect(phoneApi.consultState.value).toBe(CONSULT_STATES.CALLING);

    colleague.emit('confirmed');
    expect(phoneApi.consultState.value).toBe(CONSULT_STATES.TALKING);

    phoneApi.completeAttendedTransfer();
    expect(customer.refer).toHaveBeenCalledWith('sip:101@pbx', {
      replaces: colleague,
    });

    customer.referSubscriber.emit('accepted');
    expect(colleague.terminate).toHaveBeenCalled();
    expect(customer.terminate).toHaveBeenCalled();
    expect(customer.unhold).not.toHaveBeenCalled();
  });

  it('returns to the customer when the consult is cancelled', () => {
    const { phoneApi, customer } = startCustomerCall('+5575999990000');

    phoneApi.startConsult('101');
    sessions[1].emit('confirmed');
    phoneApi.cancelConsult();

    expect(customer.unhold).toHaveBeenCalled();
    expect(phoneApi.consultState.value).toBe(CONSULT_STATES.NONE);
    expect(phoneApi.isOnHold.value).toBe(false);
    customer.terminate();
  });
});
