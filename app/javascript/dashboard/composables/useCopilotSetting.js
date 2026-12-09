import { ref } from 'vue';
import CopilotSettingAPI from 'dashboard/api/copilotSetting';

// The account's copilot setting, read once per page load and shared by the reply box
// and the settings page (which refreshes it after saving)
const copilotSetting = ref({
  configured: false,
  enabled: true,
  auto_suggestions: false,
});
let settingRequest = null;
// Suggestions (and dismissals, as '') by "conversation:message", kept while the page
// is open so reopening a conversation does not ask the AI again
const suggestionCache = new Map();

const loadCopilotSetting = ({ force = false } = {}) => {
  if (force) settingRequest = null;
  settingRequest ??= CopilotSettingAPI.show()
    .then(response => {
      copilotSetting.value = response.data;
      return response.data;
    })
    .catch(error => {
      settingRequest = null;
      throw error;
    });
  return settingRequest;
};

export function useCopilotSetting() {
  return { copilotSetting, loadCopilotSetting, suggestionCache };
}
