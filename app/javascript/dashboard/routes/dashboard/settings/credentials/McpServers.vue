<script setup>
import { onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import McpServersAPI from 'dashboard/api/mcpServers';
import CredentialsAPI from 'dashboard/api/credentials';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';

// "Servidores MCP": tools from n8n flows or other services that the assistant can use.
// The key stays in a credential; the tools only run after the agent confirms.
const DEFAULT_AUTH_HEADER = 'Authorization';

const { t } = useI18n();

const servers = ref([]);
const credentials = ref([]);
const isLoading = ref(false);
const busyId = ref(null);
const dialogRef = ref(null);
const isSaving = ref(false);
const editing = ref(null);
const form = ref({});

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('MCP_SERVERS.ERROR');

const load = async () => {
  isLoading.value = true;
  try {
    const [serverResponse, credentialResponse] = await Promise.all([
      McpServersAPI.get(),
      CredentialsAPI.get(),
    ]);
    servers.value = serverResponse.data.payload;
    credentials.value = credentialResponse.data.payload;
  } finally {
    isLoading.value = false;
  }
};

const openForm = server => {
  editing.value = server || null;
  form.value = {
    name: server?.name || '',
    url: server?.url || '',
    auth_header: server?.auth_header || DEFAULT_AUTH_HEADER,
    credential_id: server?.credential_id || '',
  };
  dialogRef.value.open();
};

const save = async () => {
  isSaving.value = true;
  const payload = {
    mcp_server: {
      ...form.value,
      credential_id: form.value.credential_id || null,
    },
  };
  try {
    if (editing.value) {
      await McpServersAPI.update(editing.value.id, payload);
    } else {
      const { data } = await McpServersAPI.create(payload);
      if (data.last_error)
        useAlert(t('MCP_SERVERS.SYNC_FAILED', { error: data.last_error }));
    }
    dialogRef.value.close();
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSaving.value = false;
  }
};

const replace = updated => {
  servers.value = servers.value.map(server =>
    server.id === updated.id ? updated : server
  );
};

const sync = async server => {
  busyId.value = server.id;
  try {
    const { data } = await McpServersAPI.sync(server.id);
    replace(data);
    useAlert(
      data.last_error
        ? t('MCP_SERVERS.SYNC_FAILED', { error: data.last_error })
        : t('MCP_SERVERS.SYNCED', { count: data.tools.length })
    );
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    busyId.value = null;
  }
};

const updateServer = async (server, attributes) => {
  busyId.value = server.id;
  try {
    const { data } = await McpServersAPI.update(server.id, {
      mcp_server: attributes,
    });
    replace(data);
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    busyId.value = null;
  }
};

const toggleServer = (server, enabled) => updateServer(server, { enabled });

const toggleTool = (server, toolName, enabled) => {
  const current = server.enabled_tools || [];
  const enabledTools = enabled
    ? [...current, toolName]
    : current.filter(name => name !== toolName);
  updateServer(server, { enabled_tools: enabledTools });
};

const remove = async server => {
  // eslint-disable-next-line no-alert
  if (!window.confirm(t('MCP_SERVERS.DELETE_CONFIRM', { name: server.name })))
    return;
  busyId.value = server.id;
  try {
    await McpServersAPI.delete(server.id);
    await load();
  } finally {
    busyId.value = null;
  }
};

onMounted(load);
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('MCP_SERVERS.TITLE')"
        :description="$t('MCP_SERVERS.DESCRIPTION')"
      >
        <template #actions>
          <Button
            :label="$t('MCP_SERVERS.NEW')"
            icon="i-lucide-plus"
            sm
            @click="openForm()"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-3">
        <p
          class="mb-0 px-3 py-2 rounded-lg bg-n-alpha-2 text-label-small text-n-slate-11"
        >
          {{ $t('MCP_SERVERS.HELP') }}
        </p>
        <p v-if="!servers.length" class="m-0 text-body-main text-n-slate-11">
          {{ $t('MCP_SERVERS.EMPTY') }}
        </p>
        <div
          v-for="server in servers"
          :key="server.id"
          class="flex flex-col gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
        >
          <div class="flex items-start gap-3">
            <div class="flex flex-col flex-1 min-w-0 gap-0.5">
              <span class="text-body-main font-medium text-n-slate-12">
                {{ server.name }}
              </span>
              <span class="text-label-small text-n-slate-11 truncate">
                {{ server.url }}
              </span>
            </div>
            <Switch
              v-tooltip.top="$t('MCP_SERVERS.ENABLED')"
              :model-value="server.enabled"
              @update:model-value="toggleServer(server, $event)"
            />
            <Button
              v-tooltip.top="$t('MCP_SERVERS.SYNC')"
              icon="i-lucide-refresh-cw"
              :is-loading="busyId === server.id"
              slate
              ghost
              xs
              @click="sync(server)"
            />
            <Button
              v-tooltip.top="$t('MCP_SERVERS.EDIT')"
              icon="i-lucide-pencil"
              slate
              ghost
              xs
              @click="openForm(server)"
            />
            <Button
              v-tooltip.top="$t('MCP_SERVERS.DELETE')"
              icon="i-lucide-trash-2"
              ruby
              ghost
              xs
              @click="remove(server)"
            />
          </div>
          <p
            v-if="server.last_error"
            class="mb-0 px-3 py-2 rounded-lg bg-n-ruby-2 text-label-small text-n-ruby-11 break-words"
          >
            {{ server.last_error }}
          </p>
          <div v-if="server.tools.length" class="flex flex-col gap-2">
            <span class="text-label-small text-n-slate-11">
              {{ $t('MCP_SERVERS.TOOLS', { count: server.tools.length }) }}
            </span>
            <label
              v-for="tool in server.tools"
              :key="tool.name"
              class="flex items-start gap-3"
            >
              <Switch
                :model-value="(server.enabled_tools || []).includes(tool.name)"
                @update:model-value="toggleTool(server, tool.name, $event)"
              />
              <span class="flex flex-col min-w-0">
                <span class="text-label text-n-slate-12">{{ tool.name }}</span>
                <span class="text-label-small text-n-slate-11 line-clamp-2">
                  {{ tool.description }}
                </span>
              </span>
            </label>
          </div>
        </div>
      </div>

      <Dialog
        ref="dialogRef"
        :title="editing ? $t('MCP_SERVERS.EDIT') : $t('MCP_SERVERS.NEW')"
        :confirm-button-label="$t('MCP_SERVERS.SAVE')"
        :is-loading="isSaving"
        :disable-confirm-button="!form.name || !form.url"
        width="xl"
        @confirm="save"
      >
        <div class="flex flex-col gap-3">
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('MCP_SERVERS.FIELD_NAME') }}
            <input v-model="form.name" type="text" class="!mb-0" />
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('MCP_SERVERS.FIELD_URL') }}
            <input
              v-model="form.url"
              type="url"
              class="!mb-0"
              placeholder="https://n8n.exemplo.com.br/mcp/..."
            />
            <span>{{ $t('MCP_SERVERS.URL_HELP') }}</span>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('MCP_SERVERS.FIELD_CREDENTIAL') }}
            <select v-model="form.credential_id" class="!mb-0">
              <option value="">{{ $t('MCP_SERVERS.NO_CREDENTIAL') }}</option>
              <option
                v-for="credential in credentials"
                :key="credential.id"
                :value="credential.id"
              >
                {{ credential.name }}
              </option>
            </select>
            <span>{{ $t('MCP_SERVERS.CREDENTIAL_HELP') }}</span>
          </label>
          <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
            {{ $t('MCP_SERVERS.FIELD_HEADER') }}
            <input v-model="form.auth_header" type="text" class="!mb-0" />
            <span>{{ $t('MCP_SERVERS.HEADER_HELP') }}</span>
          </label>
        </div>
      </Dialog>
    </template>
  </SettingsLayout>
</template>
