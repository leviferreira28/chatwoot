<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useClipboard } from '@vueuse/core';
import { useAlert } from 'dashboard/composables';
import HubsoftAPI from 'dashboard/api/hubsoft';
import HubsoftNetworkAPI from 'dashboard/api/hubsoftNetwork';
import { hubsoftShowPppoePassword } from 'dashboard/composables/useConversationSideTabs';
import {
  formatCurrency,
  planSpeeds,
  statusClass,
} from 'dashboard/helper/hubsoft';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import HubsoftConnectionLog from './HubsoftConnectionLog.vue';

// "Rede" tab, everything about the connection in one place: contract and connection of the
// service, what the agent checks first when the customer says the internet is down; the
// PPPoE login and password to copy (the password is asked to HubSoft only on click, never
// kept); the actions that fix it (restart the CPE, drop the connection, clear the MAC); and
// the connection log. The "Suporte" tab keeps the tickets.
const props = defineProps({
  service: {
    type: Object,
    required: true,
  },
  conversationId: {
    type: [Number, String],
    default: null,
  },
});

const NETWORK_ACTIONS = [
  { key: 'reboot', icon: 'i-lucide-refresh-ccw' },
  { key: 'disconnect', icon: 'i-lucide-unplug' },
  { key: 'reset_mac', icon: 'i-lucide-eraser' },
  { key: 'reset_mac_layer2', icon: 'i-lucide-router' },
];

const { t } = useI18n();
const { copy } = useClipboard();

const password = ref('');
const isLoadingPassword = ref(false);
const runningAction = ref(null);

// Another service or conversation: the password shown before goes away
watch(
  () => [props.service.id, props.conversationId],
  () => {
    password.value = '';
  }
);

const connectionClass = computed(() => {
  if (props.service.connected === true) return 'bg-n-teal-9/10 text-n-teal-11';
  if (props.service.connected === false) return 'bg-n-ruby-9/10 text-n-ruby-11';
  return 'bg-n-alpha-2 text-n-slate-11';
});

const canAct = computed(() => Boolean(props.conversationId));

const errorOf = error =>
  error?.response?.data?.error ||
  error?.response?.data?.message ||
  t('HUBSOFT.NETWORK.ERROR');

const copyText = async text => {
  await copy(text);
  useAlert(t('HUBSOFT.COPIED'));
};

const showPassword = async () => {
  isLoadingPassword.value = true;
  try {
    const { data } = await HubsoftNetworkAPI.pppoe({
      conversationId: props.conversationId,
      serviceId: props.service.id,
    });
    password.value = data.password || '';
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isLoadingPassword.value = false;
  }
};

const runAction = async action => {
  const question = t(`HUBSOFT.NETWORK.ACTIONS.${action}.CONFIRM`, {
    login: props.service.login || props.service.plan,
  });
  // eslint-disable-next-line no-alert
  if (!window.confirm(question)) return;
  runningAction.value = action;
  try {
    const target = {
      conversationId: props.conversationId,
      serviceId: props.service.id,
    };
    // Restarting the CPE runs in a job; its result arrives in the conversation
    const { data } =
      action === 'reboot'
        ? await HubsoftAPI.rebootCpe(target)
        : await HubsoftNetworkAPI.run({ ...target, action });
    useAlert(data.message);
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    runningAction.value = null;
  }
};
</script>

<template>
  <div class="flex flex-col gap-4">
    <dl class="grid grid-cols-[auto_1fr] gap-x-3 gap-y-2 text-label-small">
      <dt class="text-n-slate-11">
        {{ $t('HUBSOFT.FIELDS.CONTRACT_STATUS') }}
      </dt>
      <dd class="justify-self-end">
        <span
          class="px-1.5 py-0.5 rounded"
          :class="statusClass(service.status_key)"
        >
          {{ service.status }}
        </span>
      </dd>
      <dt class="text-n-slate-11">
        {{ $t('HUBSOFT.FIELDS.CONNECTION_STATUS') }}
      </dt>
      <dd class="justify-self-end">
        <span class="px-1.5 py-0.5 rounded" :class="connectionClass">
          {{ service.connection_text || $t('HUBSOFT.NO_CONNECTION_DATA') }}
        </span>
      </dd>
      <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.PLAN') }}</dt>
      <dd class="text-n-slate-12 text-end">
        {{
          $t('HUBSOFT.PLAN_PRICE', {
            plan: service.plan,
            price: formatCurrency(service.price),
          })
        }}
        <span
          v-if="planSpeeds(service)"
          class="block text-label-small text-n-slate-11"
        >
          {{ planSpeeds(service) }}
        </span>
      </dd>
      <template v-if="service.last_ip">
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.IP') }}</dt>
        <dd class="text-n-slate-12 text-end tabular-nums">
          {{ service.last_ip }}
        </dd>
      </template>
      <template v-if="service.address">
        <dt class="text-n-slate-11">{{ $t('HUBSOFT.FIELDS.ADDRESS') }}</dt>
        <dd class="text-n-slate-12 text-end">{{ service.address }}</dd>
      </template>
    </dl>

    <div
      v-if="service.login"
      class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1 outline outline-1 -outline-offset-1 outline-n-weak"
    >
      <span class="flex items-center gap-1 text-label text-n-slate-12">
        <span class="i-lucide-key-round size-4" />
        {{ $t('HUBSOFT.NETWORK.PPPOE') }}
        <HelpTip
          class="ms-auto"
          :title="$t('HUBSOFT.NETWORK.PPPOE')"
          :text="$t('HUBSOFT.NETWORK.PPPOE_HELP')"
        />
      </span>
      <div class="flex items-center gap-2 text-label-small">
        <span class="w-12 shrink-0 text-n-slate-11">
          {{ $t('HUBSOFT.FIELDS.LOGIN') }}
        </span>
        <span class="flex-1 min-w-0 text-n-slate-12 font-mono break-all">
          {{ service.login }}
        </span>
        <Button
          v-tooltip.top="$t('HUBSOFT.NETWORK.COPY')"
          icon="i-lucide-copy"
          slate
          ghost
          xs
          @click="copyText(service.login)"
        />
      </div>
      <div
        v-if="hubsoftShowPppoePassword"
        class="flex items-center gap-2 text-label-small"
      >
        <span class="w-12 shrink-0 text-n-slate-11">
          {{ $t('HUBSOFT.NETWORK.PASSWORD') }}
        </span>
        <span class="flex-1 min-w-0 text-n-slate-12 font-mono break-all">
          {{ password || '••••••••' }}
        </span>
        <Button
          v-if="password"
          v-tooltip.top="$t('HUBSOFT.NETWORK.COPY')"
          icon="i-lucide-copy"
          slate
          ghost
          xs
          @click="copyText(password)"
        />
        <Button
          v-else
          :label="$t('HUBSOFT.NETWORK.SHOW_PASSWORD')"
          icon="i-lucide-eye"
          :is-loading="isLoadingPassword"
          :disabled="!canAct"
          slate
          faded
          xs
          @click="showPassword"
        />
      </div>
    </div>

    <div v-if="canAct" class="flex flex-col gap-2">
      <span class="flex items-center gap-1 text-label text-n-slate-12">
        <span class="i-lucide-wrench size-4" />
        {{ $t('HUBSOFT.NETWORK.ACTIONS_TITLE') }}
        <HelpTip
          class="ms-auto"
          :title="$t('HUBSOFT.NETWORK.ACTIONS_TITLE')"
          :text="$t('HUBSOFT.NETWORK.ACTIONS_HELP')"
        />
      </span>
      <div class="flex flex-wrap gap-2">
        <Button
          v-for="action in NETWORK_ACTIONS"
          :key="action.key"
          v-tooltip.top="$t(`HUBSOFT.NETWORK.ACTIONS.${action.key}.HINT`)"
          :label="$t(`HUBSOFT.NETWORK.ACTIONS.${action.key}.LABEL`)"
          :icon="action.icon"
          :is-loading="runningAction === action.key"
          :disabled="
            Boolean(runningAction) ||
            (action.key !== 'reboot' && !service.login)
          "
          slate
          faded
          xs
          @click="runAction(action.key)"
        />
      </div>
    </div>

    <HubsoftConnectionLog v-if="service.login" :login="service.login" />
  </div>
</template>
