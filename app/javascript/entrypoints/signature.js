// Page of a signing link of the KzSign (/assinar#<token>)
import { createApp } from 'vue';
import { createI18n } from 'vue-i18n';
import App from '../signature/App.vue';
import messages from '../signature/i18n';

const locale = navigator.language?.toLowerCase().startsWith('pt')
  ? 'pt_BR'
  : 'en';
const app = createApp(App);
app.use(
  createI18n({ legacy: false, locale, fallbackLocale: 'pt_BR', messages })
);

// The script runs once the page is read (module), so it mounts right away instead of
// waiting for every picture of the page to load
app.mount('#app');
