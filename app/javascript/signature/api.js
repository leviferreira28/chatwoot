import axios from 'axios';

// The customer's side of a signing link (/assinar#<token>). The token is the only key: it
// stays after the # (never sent in the address) and goes to the server in a header, so it
// never shows in a URL or a server log.
const token = decodeURIComponent(window.location.hash.replace(/^#/, ''));
const client = axios.create({
  baseURL: '/public/api/v1/kz_signature',
  headers: { 'X-Signature-Token': token },
});

export default {
  hasToken: Boolean(token),
  documentHeaders: { 'X-Signature-Token': token },
  documentUrl: '/public/api/v1/kz_signature/document',
  show: () => client.get(''),
  // kind: document_front, document_back or selfie; image: a Blob (JPEG)
  sendPhoto: (kind, image) => {
    const form = new FormData();
    form.append('kind', kind);
    form.append('image', image, `${kind}.jpg`);
    return client.post('/photo', form);
  },
  // channel: whatsapp or email
  sendCode: channel => client.post('/otp', { channel }),
  verifyCode: (channel, code) => client.post('/verify', { channel, code }),
  sign: payload => client.post('/sign', payload),
  refuse: reason => client.post('/refuse', { reason }),
  // The PDF as a file the browser can open (a link can't carry the header)
  documentBlobUrl: async () => {
    const { data } = await client.get('/document', { responseType: 'blob' });
    return URL.createObjectURL(data);
  },
};
