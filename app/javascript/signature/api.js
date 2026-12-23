import axios from 'axios';

// The customer's side of a signing link: the token in the address is the only key
const token = window.location.pathname.split('/').filter(Boolean)[1] || '';
const base = `/public/api/v1/kz_signatures/${encodeURIComponent(token)}`;

export default {
  documentUrl: `${base}/document`,
  show: () => axios.get(base),
  sendCode: () => axios.post(`${base}/otp`),
  verifyCode: code => axios.post(`${base}/verify`, { code }),
  sign: payload => axios.post(`${base}/sign`, payload),
  refuse: reason => axios.post(`${base}/refuse`, { reason }),
};
