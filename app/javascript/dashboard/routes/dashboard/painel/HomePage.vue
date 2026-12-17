<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { useRecentPages } from 'dashboard/composables/useRecentPages';
import { useGuidedTour } from 'dashboard/composables/useGuidedTour';
import PainelAPI from 'dashboard/api/painel';
import Avatar from 'next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import { useAccount } from 'dashboard/composables/useAccount';
import DailyMessageCard from './DailyMessageCard.vue';
import HomeAnnouncement from './HomeAnnouncement.vue';
import { accountAppearance } from 'dashboard/composables/useAccountAppearance';
import {
  activeAnnouncement,
  visibleHomeBlocks,
} from 'dashboard/helper/homeLayout';

// Home page in the style of ZPRO: greeting, what needs attention now, shortcuts and the
// pages opened lately
const { t, te } = useI18n();
const { isAdmin } = useAdmin();
const { recentPages } = useRecentPages();
const { startTour } = useGuidedTour();
const currentUser = useMapGetter('getCurrentUser');
const currentAccount = useMapGetter('getCurrentAccount');
const accountId = useMapGetter('getCurrentAccountId');

// The account record with its settings; the login's account list has no settings
const { currentAccount: accountRecord } = useAccount();
const showDailyMessage = computed(
  () => accountRecord.value?.settings?.daily_message_enabled !== false
);

// The blocks, welcome text and announcement KzNet support arranged in Aparência
const homeLayout = computed(() => accountAppearance.value.home_layout || {});
const blocks = computed(() => visibleHomeBlocks(homeLayout.value));
const announcement = computed(() => {
  const active = activeAnnouncement(homeLayout.value);
  if (!active) return null;
  return {
    ...active,
    image_url: accountAppearance.value.announcement_image_url,
  };
});

const numbers = ref(null);

const mainCards = computed(() => [
  {
    key: 'CONVERSATIONS',
    icon: 'i-lucide-message-circle',
    color: 'bg-n-teal-9/15 text-n-teal-11',
    to: { name: 'home', params: { accountId: accountId.value } },
  },
  {
    key: 'PAINEL',
    icon: 'i-lucide-chart-column',
    color: 'bg-n-blue-9/15 text-n-blue-11',
    to: { name: 'kz_painel', params: { accountId: accountId.value } },
  },
  isAdmin.value
    ? {
        key: 'SETTINGS',
        icon: 'i-lucide-settings',
        color: 'bg-n-slate-9/15 text-n-slate-11',
        to: { name: 'settings_home', params: { accountId: accountId.value } },
      }
    : {
        key: 'INTERNAL_CHAT',
        icon: 'i-lucide-messages-square',
        color: 'bg-n-violet-9/15 text-n-violet-11',
        to: {
          name: 'internal_chat_index',
          params: { accountId: accountId.value },
        },
      },
]);

const nowCards = computed(() => {
  if (!numbers.value) return [];
  const cards = [
    {
      key: 'MY_OPEN',
      value: numbers.value.my_open,
      icon: 'i-lucide-user-check',
    },
    {
      key: 'MY_ON_HOLD',
      value: numbers.value.my_on_hold,
      icon: 'i-lucide-circle-pause',
    },
    { key: 'WAITING', value: numbers.value.waiting, icon: 'i-lucide-clock' },
    {
      key: 'AUTOMATION',
      value: numbers.value.automation,
      icon: 'i-lucide-bot',
    },
    {
      key: 'RESOLVED_TODAY',
      value: numbers.value.resolved_today,
      icon: 'i-lucide-circle-check',
    },
  ];
  if (!isAdmin.value) return cards;
  return [
    ...cards,
    {
      key: 'OPEN_TOTAL',
      value: numbers.value.open_total,
      icon: 'i-lucide-messages-square',
    },
    {
      key: 'ONLINE_AGENTS',
      value: numbers.value.online_agents,
      icon: 'i-lucide-users',
    },
    {
      key: 'PAUSED_AGENTS',
      value: numbers.value.paused_agents,
      icon: 'i-lucide-coffee',
    },
  ];
});

const quickLinks = computed(() => {
  const params = { accountId: accountId.value };
  const links = [
    {
      key: 'CONVERSATIONS',
      icon: 'i-lucide-message-circle',
      to: { name: 'home', params },
    },
    {
      key: 'INTERNAL_CHAT',
      icon: 'i-lucide-messages-square',
      to: { name: 'internal_chat_index', params },
    },
    {
      key: 'CONTACTS',
      icon: 'i-lucide-contact',
      to: { name: 'contacts_dashboard_index', params },
    },
    {
      key: 'PAINEL',
      icon: 'i-lucide-chart-column',
      to: { name: 'kz_painel', params },
    },
  ];
  if (!isAdmin.value) return links;
  return [
    ...links,
    {
      key: 'SUPERVISION',
      icon: 'i-lucide-monitor-dot',
      to: { name: 'supervision_index', params },
    },
    {
      key: 'REPORTS',
      icon: 'i-lucide-chart-spline',
      to: { name: 'account_overview_reports', params },
    },
    {
      key: 'TEAMS',
      icon: 'i-lucide-users',
      to: { name: 'settings_teams_list', params },
    },
    {
      key: 'AGENTS',
      icon: 'i-lucide-user-cog',
      to: { name: 'agent_list', params },
    },
  ];
});

const pageLabel = page => {
  const key = `HOME.PAGES.${page.name}`;
  return te(key) ? t(key) : page.name.replace(/_/g, ' ');
};

onMounted(async () => {
  const timezone = Intl.DateTimeFormat().resolvedOptions().timeZone;
  const response = await PainelAPI.home(timezone);
  numbers.value = response.data;
});
</script>

<template>
  <section class="flex-1 overflow-y-auto bg-n-surface-1">
    <div class="flex flex-col gap-5 max-w-7xl mx-auto p-4 md:p-6">
      <template v-for="block in blocks" :key="block">
        <div
          v-if="block === 'greeting'"
          class="flex items-center justify-between gap-4 p-6 rounded-2xl bg-gradient-to-r from-n-teal-9/15 via-n-solid-1 to-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
          data-tour="home-greeting"
        >
          <div class="flex flex-col gap-2 min-w-0">
            <div class="flex items-center gap-3">
              <Avatar
                :name="currentUser.name"
                :src="currentUser.avatar_url"
                :size="40"
                rounded-full
              />
              <h1 class="text-heading-1 text-n-slate-12 truncate">
                {{ $t('HOME.GREETING', { name: currentUser.name }) }}
              </h1>
            </div>
            <p class="mb-0 text-body-main text-n-slate-11">
              {{ homeLayout.welcome || $t('HOME.WELCOME') }}
            </p>
            <div class="flex items-center gap-2 text-label-small">
              <span class="flex items-center gap-1 text-n-slate-11">
                <span class="i-lucide-building-2 size-3.5" />
                {{ currentAccount.name }}
              </span>
              <span
                class="px-2 py-0.5 rounded-full bg-n-teal-9/15 text-n-teal-11"
              >
                {{ isAdmin ? $t('HOME.ROLE_ADMIN') : $t('HOME.ROLE_AGENT') }}
              </span>
            </div>
          </div>
          <Button
            :label="$t('TOUR.REPLAY')"
            icon="i-lucide-map"
            slate
            faded
            sm
            @click="startTour()"
          />
        </div>
        <HomeAnnouncement
          v-else-if="block === 'announcement' && announcement"
          :announcement="announcement"
        />
        <DailyMessageCard
          v-else-if="block === 'daily_message' && showDailyMessage"
        />
        <div
          v-else-if="block === 'main_cards'"
          class="grid gap-4 md:grid-cols-3"
        >
          <router-link
            v-for="card in mainCards"
            :key="card.key"
            :to="card.to"
            class="flex flex-col items-center gap-2 p-6 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak hover:outline-n-strong text-center transition-colors"
          >
            <span
              class="grid place-content-center size-12 rounded-xl"
              :class="card.color"
            >
              <span class="size-6" :class="card.icon" />
            </span>
            <span class="text-heading-3 text-n-slate-12">
              {{ $t(`HOME.CARDS.${card.key}.TITLE`) }}
            </span>
            <span class="text-body-main text-n-slate-11">
              {{ $t(`HOME.CARDS.${card.key}.DESCRIPTION`) }}
            </span>
          </router-link>
        </div>
        <div
          v-else-if="block === 'now'"
          class="flex flex-col gap-4 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
          data-tour="home-now"
        >
          <h3 class="flex items-center gap-2 text-heading-3 text-n-slate-12">
            <span class="i-lucide-activity size-4 text-n-teal-11" />
            {{ $t('HOME.NOW.TITLE') }}
          </h3>
          <div class="grid gap-3 grid-cols-2 md:grid-cols-4">
            <div
              v-for="card in nowCards"
              :key="card.key"
              class="flex items-center gap-3 p-3 rounded-lg bg-n-alpha-1"
            >
              <span class="size-5 text-n-slate-11" :class="card.icon" />
              <div class="flex flex-col">
                <span
                  class="text-xl font-semibold tabular-nums text-n-slate-12"
                >
                  {{ card.value ?? 0 }}
                </span>
                <span class="text-xs text-n-slate-11">
                  {{ $t(`HOME.NOW.${card.key}`) }}
                </span>
              </div>
            </div>
          </div>
        </div>
        <div
          v-else-if="block === 'recent' && recentPages.length"
          class="flex flex-col gap-3 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
        >
          <h3 class="flex items-center gap-2 text-heading-3 text-n-slate-12">
            <span class="i-lucide-history size-4 text-n-teal-11" />
            {{ $t('HOME.RECENT') }}
          </h3>
          <div class="flex flex-wrap gap-2">
            <router-link
              v-for="page in recentPages"
              :key="page.path"
              :to="page.path"
              class="px-3 py-1.5 rounded-lg text-sm text-n-slate-12 outline outline-1 -outline-offset-1 outline-n-weak hover:bg-n-alpha-1 capitalize"
            >
              {{ pageLabel(page) }}
            </router-link>
          </div>
        </div>
        <div
          v-else-if="block === 'shortcuts'"
          class="grid gap-4 lg:grid-cols-2"
        >
          <div
            class="flex flex-col gap-3 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
          >
            <h3 class="flex items-center gap-2 text-heading-3 text-n-slate-12">
              <span class="i-lucide-zap size-4 text-n-amber-11" />
              {{ $t('HOME.TIPS.TITLE') }}
            </h3>
            <ul class="flex flex-col gap-2.5 m-0 p-0 list-none">
              <li
                v-for="tip in [
                  'PAINEL',
                  'PAUSE',
                  'HOLD',
                  'INTERNAL_CHAT',
                  'SHORTCUTS',
                ]"
                :key="tip"
                class="flex items-start gap-2 text-sm text-n-slate-12"
              >
                <span
                  class="i-lucide-check size-4 mt-0.5 flex-shrink-0 text-n-teal-11"
                />
                {{ $t(`HOME.TIPS.${tip}`) }}
              </li>
            </ul>
          </div>
          <div
            class="flex flex-col gap-3 p-5 rounded-xl bg-n-solid-1 outline outline-1 -outline-offset-1 outline-n-weak"
          >
            <h3 class="flex items-center gap-2 text-heading-3 text-n-slate-12">
              <span class="i-lucide-layout-grid size-4 text-n-teal-11" />
              {{ $t('HOME.QUICK.TITLE') }}
            </h3>
            <div class="grid gap-1 sm:grid-cols-2">
              <router-link
                v-for="link in quickLinks"
                :key="link.key"
                :to="link.to"
                class="flex items-center gap-3 p-2 rounded-lg hover:bg-n-alpha-1"
              >
                <span class="size-4 text-n-slate-11" :class="link.icon" />
                <span class="flex flex-col">
                  <span class="text-sm text-n-slate-12">
                    {{ $t(`HOME.QUICK.${link.key}.TITLE`) }}
                  </span>
                  <span class="text-xs text-n-slate-11">
                    {{ $t(`HOME.QUICK.${link.key}.DESCRIPTION`) }}
                  </span>
                </span>
              </router-link>
            </div>
          </div>
        </div>
      </template>
    </div>
  </section>
</template>
