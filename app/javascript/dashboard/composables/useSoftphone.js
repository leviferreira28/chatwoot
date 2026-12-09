import { computed, ref } from 'vue';
import JsSIP from 'jssip';
import SipCredentialAPI from 'dashboard/api/sipCredential';
import CallLogsAPI from 'dashboard/api/callLogs';
import ContactAPI from 'dashboard/api/contacts';
import {
  CALL_STATES,
  CONNECTION_STATES,
  CONSULT_STATES,
  contactSearchKey,
  normalizeDialNumber,
} from 'dashboard/helper/softphone';

const RINGTONE_URL = '/audio/dashboard/ringtone.mp3';
const STUN_SERVERS = [{ urls: 'stun:stun.l.google.com:19302' }];
const MEDIA_CONSTRAINTS = { audio: true, video: false };

// One phone per browser tab, shared by the widget, the contact panel and the profile page
const settings = ref(null);
const connectionState = ref(CONNECTION_STATES.NOT_CONFIGURED);
const callState = ref(CALL_STATES.IDLE);
const remoteNumber = ref('');
const matchedContact = ref(null);
const isMuted = ref(false);
const isOnHold = ref(false);
const callStartedAt = ref(null);
const isPanelOpen = ref(false);
// Attended transfer: the customer waits on hold while the agent talks to the colleague
const consultState = ref(CONSULT_STATES.NONE);
const consultTarget = ref('');

let userAgent = null;
let currentSession = null;
let consultSession = null;
let isTransferring = false;
let currentCall = null;
const remoteAudio = new Audio();
remoteAudio.autoplay = true;
const ringtone = new Audio(RINGTONE_URL);
ringtone.loop = true;

const stopRingtone = () => {
  ringtone.pause();
  ringtone.currentTime = 0;
};

const attachRemoteAudio = peerConnection => {
  peerConnection.addEventListener('track', event => {
    const [stream] = event.streams;
    remoteAudio.srcObject = stream || new MediaStream([event.track]);
  });
};

const findContact = async number => {
  matchedContact.value = null;
  const searchKey = contactSearchKey(number);
  if (!searchKey) return;
  try {
    const response = await ContactAPI.search(searchKey);
    const [contact] = response.data.payload;
    if (callState.value !== CALL_STATES.IDLE && contact) {
      matchedContact.value = contact;
    }
  } catch (error) {
    // The call works without the contact name
  }
};

const logCall = () => {
  if (!currentCall) return;
  const { direction, number, answeredAt, startedAt } = currentCall;
  const durationSeconds = answeredAt
    ? Math.round((Date.now() - answeredAt) / 1000)
    : 0;
  CallLogsAPI.log({
    phone: number,
    direction,
    status: answeredAt ? 'answered' : 'missed',
    durationSeconds,
    startedAt: Math.floor(startedAt / 1000),
  }).catch(() => {});
};

const endSession = session => {
  if (session && !session.isEnded()) session.terminate();
};

const clearConsult = () => {
  consultSession = null;
  isTransferring = false;
  consultState.value = CONSULT_STATES.NONE;
  consultTarget.value = '';
};

const resetCall = () => {
  stopRingtone();
  endSession(consultSession);
  clearConsult();
  logCall();
  currentSession = null;
  currentCall = null;
  callState.value = CALL_STATES.IDLE;
  remoteNumber.value = '';
  matchedContact.value = null;
  isMuted.value = false;
  isOnHold.value = false;
  callStartedAt.value = null;
  remoteAudio.srcObject = null;
};

const markAnswered = () => {
  stopRingtone();
  currentCall.answeredAt = Date.now();
  callStartedAt.value = currentCall.answeredAt;
  callState.value = CALL_STATES.IN_CALL;
};

const trackSession = (session, direction, number) => {
  currentSession = session;
  currentCall = { direction, number, answeredAt: null, startedAt: Date.now() };
  remoteNumber.value = number;
  isPanelOpen.value = true;
  session.on('confirmed', markAnswered);
  session.on('ended', resetCall);
  session.on('failed', resetCall);
  findContact(number);
};

const handleIncomingSession = session => {
  if (currentSession) {
    // Busy on another call: let the PBX send it to the next destination
    session.terminate({ status_code: 486, reason_phrase: 'Busy Here' });
    return;
  }
  session.on('peerconnection', event =>
    attachRemoteAudio(event.peerconnection)
  );
  trackSession(session, 'inbound', session.remote_identity.uri.user);
  callState.value = CALL_STATES.INCOMING;
  ringtone.play().catch(() => {});
};

const disconnect = () => {
  if (userAgent) {
    userAgent.stop();
    userAgent = null;
  }
  connectionState.value = settings.value?.configured
    ? CONNECTION_STATES.DISCONNECTED
    : CONNECTION_STATES.NOT_CONFIGURED;
};

const connect = () => {
  disconnect();
  const {
    configured,
    websocket_url: websocketUrl,
    sip_domain: sipDomain,
    sip_username: sipUsername,
    sip_password: sipPassword,
  } = settings.value || {};
  if (!configured || !websocketUrl || !sipDomain) {
    connectionState.value = CONNECTION_STATES.NOT_CONFIGURED;
    return;
  }

  connectionState.value = CONNECTION_STATES.CONNECTING;
  userAgent = new JsSIP.UA({
    sockets: [new JsSIP.WebSocketInterface(websocketUrl)],
    uri: `sip:${sipUsername}@${sipDomain}`,
    password: sipPassword,
    register: true,
    session_timers: false,
  });
  userAgent.on('registered', () => {
    connectionState.value = CONNECTION_STATES.REGISTERED;
  });
  userAgent.on('unregistered', () => {
    connectionState.value = CONNECTION_STATES.DISCONNECTED;
  });
  userAgent.on('disconnected', () => {
    connectionState.value = CONNECTION_STATES.DISCONNECTED;
  });
  userAgent.on('registrationFailed', () => {
    connectionState.value = CONNECTION_STATES.FAILED;
  });
  userAgent.on('newRTCSession', ({ session, originator }) => {
    if (originator === 'remote') handleIncomingSession(session);
  });
  userAgent.start();
};

export function useSoftphone() {
  const isRegistered = computed(
    () => connectionState.value === CONNECTION_STATES.REGISTERED
  );
  const isConfigured = computed(() => !!settings.value?.configured);

  const loadSettings = async () => {
    const response = await SipCredentialAPI.show();
    settings.value = response.data;
    return settings.value;
  };

  const start = async () => {
    await loadSettings();
    connect();
  };

  const call = rawNumber => {
    const number = normalizeDialNumber(
      rawNumber,
      settings.value?.dial_strip_prefix
    );
    if (!number || !userAgent || currentSession) return;

    const session = userAgent.call(
      `sip:${number}@${settings.value.sip_domain}`,
      {
        mediaConstraints: MEDIA_CONSTRAINTS,
        pcConfig: { iceServers: STUN_SERVERS },
      }
    );
    attachRemoteAudio(session.connection);
    trackSession(session, 'outbound', number);
    callState.value = CALL_STATES.CALLING;
  };

  const answer = () => {
    if (!currentSession || callState.value !== CALL_STATES.INCOMING) return;
    stopRingtone();
    currentSession.answer({
      mediaConstraints: MEDIA_CONSTRAINTS,
      pcConfig: { iceServers: STUN_SERVERS },
    });
  };

  const hangUp = () => {
    if (!currentSession) return;
    currentSession.terminate();
  };

  const toggleMute = () => {
    if (!currentSession) return;
    if (isMuted.value) {
      currentSession.unmute({ audio: true });
    } else {
      currentSession.mute({ audio: true });
    }
    isMuted.value = !isMuted.value;
  };

  const toggleHold = () => {
    if (!currentSession) return;
    if (isOnHold.value) {
      currentSession.unhold();
    } else {
      currentSession.hold();
    }
    isOnHold.value = !isOnHold.value;
  };

  const sendDigit = digit => {
    if (currentSession && callState.value === CALL_STATES.IN_CALL) {
      currentSession.sendDTMF(digit);
    }
  };

  const transfer = rawTarget => {
    const target = normalizeDialNumber(
      rawTarget,
      settings.value?.dial_strip_prefix
    );
    if (!currentSession || !target) return;
    currentSession.refer(`sip:${target}@${settings.value.sip_domain}`);
  };

  const startConsult = rawTarget => {
    const target = normalizeDialNumber(
      rawTarget,
      settings.value?.dial_strip_prefix
    );
    if (!currentSession || consultSession || !target) return;

    if (!isOnHold.value) {
      currentSession.hold();
      isOnHold.value = true;
    }
    consultTarget.value = target;
    consultState.value = CONSULT_STATES.CALLING;
    consultSession = userAgent.call(
      `sip:${target}@${settings.value.sip_domain}`,
      {
        mediaConstraints: MEDIA_CONSTRAINTS,
        pcConfig: { iceServers: STUN_SERVERS },
      }
    );
    attachRemoteAudio(consultSession.connection);
    consultSession.on('confirmed', () => {
      consultState.value = CONSULT_STATES.TALKING;
    });
    const backToCustomer = () => {
      const transferred = isTransferring;
      clearConsult();
      if (transferred || !currentSession || currentSession.isEnded()) return;
      if (isOnHold.value) {
        currentSession.unhold();
        isOnHold.value = false;
        // The customer's audio replaces the colleague's again
        const [receiver] = currentSession.connection.getReceivers();
        if (receiver?.track) {
          remoteAudio.srcObject = new MediaStream([receiver.track]);
        }
      }
    };
    consultSession.on('ended', backToCustomer);
    consultSession.on('failed', backToCustomer);
  };

  const cancelConsult = () => {
    endSession(consultSession);
  };

  // Hands the customer to the colleague the agent is talking to (REFER with Replaces)
  const completeAttendedTransfer = () => {
    if (!currentSession || !consultSession) return;
    if (consultState.value !== CONSULT_STATES.TALKING) return;
    isTransferring = true;
    const subscriber = currentSession.refer(
      consultSession.remote_identity.uri,
      { replaces: consultSession }
    );
    subscriber.on('accepted', () => {
      // The PBX now bridges customer and colleague; drop both of our legs
      endSession(consultSession);
      endSession(currentSession);
    });
    subscriber.on('failed', () => {
      isTransferring = false;
    });
  };

  return {
    consultState,
    consultTarget,
    startConsult,
    cancelConsult,
    completeAttendedTransfer,
    settings,
    connectionState,
    callState,
    remoteNumber,
    matchedContact,
    isMuted,
    isOnHold,
    callStartedAt,
    isPanelOpen,
    isRegistered,
    isConfigured,
    loadSettings,
    start,
    stop: disconnect,
    call,
    answer,
    hangUp,
    toggleMute,
    toggleHold,
    sendDigit,
    transfer,
  };
}
