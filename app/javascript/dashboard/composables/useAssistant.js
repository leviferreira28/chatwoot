import { reactive, ref } from 'vue';
import AssistantAPI from 'dashboard/api/assistant';

// Whether the account linked the assistant (asked once per page load), and one chat per
// conversation (or the general one of the top bar), kept while the page is open
export const isAssistantEnabled = ref(false);
// The mascot's name and picture, set in Settings › IA
export const assistantProfile = reactive({ name: '', avatarUrl: '' });
let statusRequest = null;

const fetchStatus = () =>
  AssistantAPI.status()
    .then(({ data }) => {
      isAssistantEnabled.value = data.enabled;
      assistantProfile.name = data.name || '';
      assistantProfile.avatarUrl = data.avatar_url || '';
    })
    .catch(() => {
      statusRequest = null;
    });

export const loadAssistantStatus = () => {
  statusRequest ??= fetchStatus();
  return statusRequest;
};

// After Settings › IA changes the assistant
export const reloadAssistantStatus = () => {
  statusRequest = fetchStatus();
  return statusRequest;
};

// The assistant's column beside the conversation, and a question to ask as soon as it opens
// (from the ✨ menu of the reply box)
export const isAssistantColumnOpen = ref(false);
export const queuedQuestion = ref('');

export const openAssistantColumn = (question = '') => {
  isAssistantColumnOpen.value = true;
  queuedQuestion.value = question;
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
