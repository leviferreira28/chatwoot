// The sign-in page set in Super Admin › Tela de login, sent with the page config
// (window.globalConfig.KZ_LOGIN); blank fields keep the KzChat defaults
export const loginAppearance = () => window.globalConfig?.KZ_LOGIN || {};

export const isCenteredLogin = () => loginAppearance().style === 'centered';
