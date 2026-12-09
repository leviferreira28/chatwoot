// Common providers; "other" keeps whatever the admin types
export const SMTP_PRESETS = [
  { key: 'GMAIL', address: 'smtp.gmail.com', port: 587, security: 'starttls' },
  {
    key: 'MICROSOFT',
    address: 'smtp.office365.com',
    port: 587,
    security: 'starttls',
  },
  {
    key: 'HOSTINGER',
    address: 'smtp.hostinger.com',
    port: 465,
    security: 'ssl',
  },
  { key: 'ZOHO', address: 'smtp.zoho.com', port: 465, security: 'ssl' },
];

export const SMTP_SECURITY_OPTIONS = ['starttls', 'ssl', 'none'];
