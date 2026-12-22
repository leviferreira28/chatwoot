import { ref } from 'vue';

// A ticket the close dialog asks the Suporte tab to prepare ("Abrir chamado"): the tab opens
// on Novo chamado with the type and description suggested by the AI agent's handover, as a
// record already closed. { conversationId, ticketTypeId, description }, taken once.
export const hubsoftTicketDraft = ref(null);
