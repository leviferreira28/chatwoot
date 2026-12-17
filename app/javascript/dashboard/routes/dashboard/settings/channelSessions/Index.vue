<script setup>
import {
  computed,
  onActivated,
  onDeactivated,
  onMounted,
  onUnmounted,
  ref,
} from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import ChannelSessionsAPI from 'dashboard/api/channelSessions';
import WhatsappQrAPI from 'dashboard/api/whatsappQr';
import {
  VIEW_MODES,
  arrangeChannels,
  mergeChannelSessions,
} from 'dashboard/helper/channelSessions';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import ChannelSessionCard from './ChannelSessionCard.vue';
import InboxMigrationDialog from 'dashboard/components-next/inboxMigration/InboxMigrationDialog.vue';
import { migrationTargets } from 'dashboard/helper/inboxMigration';

// "Canais", like ZPRO's: every channel of the account as a card with its connection,
// refreshed while the page is open, with the buttons to create a channel and open its
// settings. It replaces Chatwoot's inbox list in the menu.
const REFRESH_MS = 30000;

const { t } = useI18n();
const router = useRouter();
const inboxes = useMapGetter('inboxes/getInboxes');
const accountId = useMapGetter('getCurrentAccountId');

const sessions = ref([]);
const isLoading = ref(true);
const viewMode = ref(VIEW_MODES[0]);
const disconnectDialogRef = ref(null);
const pendingDisconnect = ref(null);
const busyInboxId = ref(null);
const migrationDialogRef = ref(null);
let refreshTimer = null;

const viewLabels = computed(() => ({
  default: t('CHANNEL_SESSIONS.VIEWS.DEFAULT'),
  az: t('CHANNEL_SESSIONS.VIEWS.AZ'),
  type: t('CHANNEL_SESSIONS.VIEWS.TYPE'),
  status: t('CHANNEL_SESSIONS.VIEWS.STATUS'),
  hybrid: t('CHANNEL_SESSIONS.VIEWS.HYBRID'),
}));
const statusGroupLabels = computed(() => ({
  connected: t('CHANNEL_SESSIONS.STATUS.CONNECTED'),
  connecting: t('CHANNEL_SESSIONS.STATUS.CONNECTING'),
  disconnected: t('CHANNEL_SESSIONS.STATUS.DISCONNECTED'),
  paused: t('CHANNEL_SESSIONS.STATUS.PAUSED'),
}));

const inboxById = computed(
  () => new Map(inboxes.value.map(inbox => [inbox.id, inbox]))
);
const channels = computed(() =>
  mergeChannelSessions(inboxes.value, sessions.value)
);
const groups = computed(() => arrangeChannels(channels.value, viewMode.value));
const groupTitle = key =>
  viewMode.value === 'status' ? statusGroupLabels.value[key] : key;

const load = async () => {
  try {
    const { data } = await ChannelSessionsAPI.get();
    sessions.value = data.payload;
  } catch (error) {
    useAlert(t('CHANNEL_SESSIONS.LOAD_ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const startRefresh = () => {
  clearInterval(refreshTimer);
  refreshTimer = setInterval(load, REFRESH_MS);
};

const openChannel = channel => {
  router.push({
    name: 'settings_inbox_show',
    params: {
      accountId: accountId.value,
      inboxId: channel.id,
      tab: 'configuration',
    },
  });
};

// "Transferir atendimentos" only between inboxes of the same WhatsApp number
const canMigrate = channel =>
  migrationTargets(inboxes.value, [channel.id]).length > 0;
const openMigration = channel =>
  migrationDialogRef.value.open({ inbox: inboxById.value.get(channel.id) });

const askDisconnect = channel => {
  pendingDisconnect.value = channel;
  disconnectDialogRef.value.open();
};

const disconnect = async () => {
  const channel = pendingDisconnect.value;
  disconnectDialogRef.value.close();
  busyInboxId.value = channel.id;
  try {
    await WhatsappQrAPI.logout(channel.id);
    useAlert(t('CHANNEL_SESSIONS.DISCONNECTED'));
    await load();
  } catch (error) {
    useAlert(
      error?.response?.data?.message || t('CHANNEL_SESSIONS.DISCONNECT_ERROR')
    );
  } finally {
    busyInboxId.value = null;
  }
};

onMounted(() => {
  load();
  startRefresh();
});
onActivated(() => {
  load();
  startRefresh();
});
onDeactivated(() => clearInterval(refreshTimer));
onUnmounted(() => clearInterval(refreshTimer));
</script>

<template>
  <SettingsLayout :is-loading="isLoading">
    <template #header>
      <BaseSettingsHeader
        :title="$t('CHANNEL_SESSIONS.TITLE')"
        :description="$t('CHANNEL_SESSIONS.DESCRIPTION')"
        feature-name="inboxes"
      >
        <template #actions>
          <router-link :to="{ name: 'settings_inbox_new' }">
            <Button
              :label="$t('SETTINGS.INBOXES.NEW_INBOX')"
              icon="i-lucide-plus"
              size="sm"
            />
          </router-link>
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-5 w-full">
        <div class="flex flex-wrap items-center gap-2">
          <span class="text-label-small text-n-slate-11">
            {{ $t('CHANNEL_SESSIONS.VIEW') }}
          </span>
          <button
            v-for="mode in VIEW_MODES"
            :key="mode"
            type="button"
            class="h-8 px-3 rounded-lg border text-sm"
            :class="
              viewMode === mode
                ? 'border-n-brand bg-n-brand text-white'
                : 'border-n-weak text-n-slate-12 hover:bg-n-alpha-2'
            "
            @click="viewMode = mode"
          >
            {{ viewLabels[mode] }}
          </button>
        </div>

        <p
          v-if="groups.every(group => !group.items.length)"
          class="text-body-main text-n-slate-11"
        >
          {{ $t('CHANNEL_SESSIONS.EMPTY') }}
        </p>
        <section
          v-for="group in groups"
          :key="group.key || 'all'"
          class="flex flex-col gap-3"
        >
          <h2
            v-if="group.key"
            class="text-heading-3 text-n-slate-12 first-letter:uppercase"
          >
            {{
              $t('CHANNEL_SESSIONS.GROUP', {
                name: groupTitle(group.key),
                count: group.items.length,
              })
            }}
          </h2>
          <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            <ChannelSessionCard
              v-for="channel in group.items"
              :key="channel.id"
              :channel="channel"
              :inbox="inboxById.get(channel.id)"
              :is-busy="busyInboxId === channel.id"
              :can-migrate="canMigrate(channel)"
              @disconnect="askDisconnect"
              @migrate="openMigration"
              @open="openChannel"
            />
          </div>
        </section>
      </div>

      <Dialog
        ref="disconnectDialogRef"
        :title="$t('CHANNEL_SESSIONS.DISCONNECT_TITLE')"
        :description="
          $t('CHANNEL_SESSIONS.DISCONNECT_DESCRIPTION', {
            name: pendingDisconnect?.name || '',
          })
        "
        :confirm-button-label="$t('CHANNEL_SESSIONS.DISCONNECT')"
        width="sm"
        @confirm="disconnect"
      />
      <InboxMigrationDialog ref="migrationDialogRef" @migrated="load" />
    </template>
  </SettingsLayout>
</template>
