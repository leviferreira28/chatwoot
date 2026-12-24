// The KzSign signing page (/assinar) builds its own small stylesheet: the same theme as the
// app, but only the classes the page uses, so a customer's phone doesn't download the
// dashboard's whole stylesheet before showing the contract.
const tailwindConfig = require('./tailwind.config');

module.exports = {
  ...tailwindConfig,
  content: [
    './app/javascript/signature/**/*.vue',
    './app/javascript/signature/**/*.js',
    './app/views/kz_signature_pages/**/*.erb',
  ],
};
