// Page of a signing link of the KzSign (/assinar#<token>)
import { createApp } from 'vue';
import { createI18n } from 'vue-i18n';
import App from '../signature/App.vue';
import messages from '../signature/i18n';

const locale = navigator.language?.toLowerCase().startsWith('pt')
  ? 'pt_BR'
  : 'en';
// Follows the phone's light or dark theme
const darkTheme = window.matchMedia('(prefers-color-scheme: dark)');
const applyTheme = () =>
  document.documentElement.classList.toggle('dark', darkTheme.matches);
applyTheme();
darkTheme.addEventListener('change', applyTheme);

const app = createApp(App);
app.use(
  createI18n({ legacy: false, locale, fallbackLocale: 'pt_BR', messages })
);

window.onload = () => {
  app.mount('#app');
};
