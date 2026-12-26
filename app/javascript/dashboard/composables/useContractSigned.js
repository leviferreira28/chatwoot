import { ref } from 'vue';

// Conversations whose customer just signed a contract and nobody opened the Contratos tab
// since: a green dot on that tab. Kept in this browser, so it survives a page reload.
const STORAGE_KEY = 'kzchat.contract_signed';
const MAX_KEPT = 50;

const stored = () => {
  try {
    return JSON.parse(window.localStorage.getItem(STORAGE_KEY)) || [];
  } catch (error) {
    return [];
  }
};

const pending = ref(stored());

const save = () => {
  try {
    window.localStorage.setItem(
      STORAGE_KEY,
      JSON.stringify(pending.value.slice(-MAX_KEPT))
    );
  } catch (error) {
    // Storage off (private mode): the dot lasts until the page reloads
  }
};

export const markContractSigned = conversationId => {
  const id = Number(conversationId);
  if (!id || pending.value.includes(id)) return;
  pending.value = [...pending.value, id];
  save();
};

export const clearContractSigned = conversationId => {
  const id = Number(conversationId);
  if (!pending.value.includes(id)) return;
  pending.value = pending.value.filter(item => item !== id);
  save();
};

export const hasContractSigned = conversationId =>
  pending.value.includes(Number(conversationId));
