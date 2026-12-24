import ZapsignAPI from 'dashboard/api/zapsign';
import KzSignaturesAPI from 'dashboard/api/kzSignatures';

// The two ways a contract goes for signature from the "Contratos" tab, behind the same
// calls: the KzSign (own signature, models are .docx in KzChat) and ZapSign.
// Each model gets a `key` (the KzChat id or the ZapSign token). Only KzSign has options for
// what the customer goes through (defaultOptions; a model brings its own).
export const KZCHAT = 'kzchat';
export const ZAPSIGN = 'zapsign';

export const CONTRACT_PROVIDERS = {
  [KZCHAT]: {
    templates: async () => {
      const { data } = await KzSignaturesAPI.templates();
      return {
        items: data.payload.map(item => ({
          key: String(item.id),
          name: item.name,
        })),
        defaultOptions: data.default_options,
      };
    },
    template: async (key, conversationId) =>
      (await KzSignaturesAPI.template(key, conversationId)).data,
    documents: async conversationId =>
      (await KzSignaturesAPI.documents(conversationId)).data.payload,
    sendModel: ({ conversationId, key, signerName, answers, options }) =>
      KzSignaturesAPI.send({
        conversation_id: conversationId,
        template_id: key,
        signer_name: signerName,
        answers,
        options,
      }),
    sendPdf: args => KzSignaturesAPI.sendPdf(args),
    cancel: (id, args) => KzSignaturesAPI.cancel(id, args),
  },
  [ZAPSIGN]: {
    templates: async () => {
      const { data } = await ZapsignAPI.templates();
      return {
        items: data.payload.map(item => ({ key: item.token, name: item.name })),
        defaultOptions: null,
      };
    },
    template: async (key, conversationId) =>
      (await ZapsignAPI.template(key, conversationId)).data,
    documents: async conversationId =>
      (await ZapsignAPI.documents(conversationId)).data.payload,
    sendModel: ({ conversationId, key, name, signerName, answers }) =>
      ZapsignAPI.send({
        conversation_id: conversationId,
        template_token: key,
        template_name: name,
        signer_name: signerName,
        answers,
      }),
    sendPdf: args => ZapsignAPI.sendPdf(args),
    cancel: (id, args) => ZapsignAPI.cancel(id, args),
  },
};
