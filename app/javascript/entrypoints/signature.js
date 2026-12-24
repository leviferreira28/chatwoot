// Page of a signing link of the Assinatura KzChat (/assinar#<token>)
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

window.onload = () => {
  app.mount('#app');
};
