import ZapsignAPI from 'dashboard/api/zapsign';
import KzSignaturesAPI from 'dashboard/api/kzSignatures';

// The two ways a contract goes for signature from the "Contratos" tab, behind the same
// calls: the KzSign (own signature) and ZapSign. The agent attaches the contract already
// filled in (PDF or Word); the contract models are for the AI agents.
export const KZCHAT = 'kzchat';
export const ZAPSIGN = 'zapsign';

export const CONTRACT_PROVIDERS = {
  [KZCHAT]: {
    documents: async conversationId =>
      (await KzSignaturesAPI.documents(conversationId)).data.payload,
    sendPdf: args => KzSignaturesAPI.sendPdf(args),
    cancel: (id, args) => KzSignaturesAPI.cancel(id, args),
  },
  [ZAPSIGN]: {
    documents: async conversationId =>
      (await ZapsignAPI.documents(conversationId)).data.payload,
    sendPdf: args => ZapsignAPI.sendPdf(args),
    cancel: (id, args) => ZapsignAPI.cancel(id, args),
  },
};
