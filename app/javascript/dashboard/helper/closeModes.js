// Ways to close a conversation (Conversations::CloseOptionsService). Administrators use
// all of them; agents use the ones the account allows (agent_close_modes), the usual close
// and the farewell when the account has not chosen.
export const CLOSE_MODES = ['default', 'farewell', 'direct'];
export const DEFAULT_AGENT_CLOSE_MODES = ['default', 'farewell'];

export const agentCloseModes = settings => {
  const modes = settings?.agent_close_modes;
  if (!Array.isArray(modes) || !modes.length) return DEFAULT_AGENT_CLOSE_MODES;
  return CLOSE_MODES.filter(mode => modes.includes(mode));
};

export const allowedCloseModes = (settings, isAdmin) =>
  isAdmin ? CLOSE_MODES : agentCloseModes(settings);
