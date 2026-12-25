<script setup>
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// "Ramal" on the add/edit agent dialogs: the softphone login (SIP user and password) the agent
// uses in Perfil › Telefone. Blank user: no extension; blank password on a saved one keeps it.
defineProps({
  hasSaved: { type: Boolean, default: false },
});

const username = defineModel('username', { type: String, default: '' });
const password = defineModel('password', { type: String, default: '' });
</script>

<template>
  <div class="grid w-full grid-cols-1 gap-x-3 md:grid-cols-2">
    <label>
      <span class="inline-flex items-center gap-1">
        {{ $t('AGENT_MGMT.SIP_EXTENSION.USERNAME') }}
        <HelpTip :text="$t('AGENT_MGMT.SIP_EXTENSION.HELP')" />
      </span>
      <input
        v-model="username"
        type="text"
        autocomplete="off"
        :placeholder="$t('AGENT_MGMT.SIP_EXTENSION.USERNAME_PLACEHOLDER')"
      />
    </label>
    <label>
      {{ $t('AGENT_MGMT.SIP_EXTENSION.PASSWORD') }}
      <input
        v-model="password"
        type="password"
        autocomplete="new-password"
        :disabled="!username.trim()"
        :placeholder="
          hasSaved
            ? $t('AGENT_MGMT.SIP_EXTENSION.PASSWORD_KEEP')
            : $t('AGENT_MGMT.SIP_EXTENSION.PASSWORD_PLACEHOLDER')
        "
      />
    </label>
  </div>
</template>
