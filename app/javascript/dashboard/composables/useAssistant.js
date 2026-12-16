import { reactive, ref } from 'vue';
import AssistantAPI from 'dashboard/api/assistant';

// Whether the account linked the assistant (asked once per page load), and one chat per
// conversation (or the general one of the top bar), kept while the page is open
export const isAssistantEnabled = ref(false);
let statusRequest = null;

export const loadAssistantStatus = () => {
  statusRequest ??= AssistantAPI.status()
    .then(response => {
      isAssistantEnabled.value = response.data.enabled;
    })
    .catch(() => {
      statusRequest = null;
    });
  return statusRequest;
};

const GENERAL_CHAT = 'general';
const sessions = reactive({});

export const assistantSession = conversationId => {
  const key = conversationId || GENERAL_CHAT;
  sessions[key] ??= { messages: [], pending: [], isLoading: false };
  return sessions[key];
};

// "Nome: valor" lines of an action's arguments, for the confirmation card
export const describeArguments = args =>
  Object.entries(args || {})
    .filter(([, value]) => value !== null && value !== '')
    .map(
      ([key, value]) =>
        `${key}: ${typeof value === 'object' ? JSON.stringify(value) : value}`
    );
