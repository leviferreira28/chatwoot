// The steps of the signing page, in order (the code ones come only when the contract asks)
export const STEPS = {
  READ: 'read',
  IDENTITY: 'identity',
  PHOTOS: 'photos',
  SIGN: 'sign',
  CODE: 'code',
  DONE: 'done',
};

// The handwriting fonts of the typed signature: the class shows it, the family draws it
export const SIGNATURE_FONTS = [
  {
    key: 'dancing',
    className: 'font-kzsign-dancing',
    family: 'KzSign Dancing',
  },
  { key: 'vibes', className: 'font-kzsign-vibes', family: 'KzSign Vibes' },
  { key: 'caveat', className: 'font-kzsign-caveat', family: 'KzSign Caveat' },
];

export const CODE_LENGTH = 6;
export const RESEND_SECONDS = 60;
export const POLL_MS = 3000;
export const LOCATION_TIMEOUT_MS = 15000;
export const SIGNATURE_INK = '#0F172A';

// Which instructions fit the phone the customer is on
export const platform = () => {
  const agent = navigator.userAgent || '';
  if (/iPhone|iPad|iPod/i.test(agent)) return 'IOS';
  if (/Android/i.test(agent)) return 'ANDROID';
  return 'OTHER';
};
