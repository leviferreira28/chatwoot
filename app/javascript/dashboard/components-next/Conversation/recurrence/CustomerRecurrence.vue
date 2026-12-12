<script setup>
import { computed, ref, watch } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import { frontendURL } from 'dashboard/helper/URLHelper';
import { messageStamp } from 'shared/helpers/timeHelper';
import {
  DEFAULT_RECURRENCE_DAYS,
  RECURRENCE_PERIODS,
  recurrenceBarWidth,
  recurrenceLevel,
} from 'dashboard/helper/recurrence';

// How many other conversations the customer's number had in the period (8, 15, 30 days
// or 3 months), with a bar that goes from green to red as they pile up. The phones of the
// selected HubSoft customer count too, so a customer who writes from another number shows.
// A customer with more than one service is counted by the selected service (the
// conversations marked with it), with a switch to see all of them.
const props = defineProps({
  conversationId: {
    type: [Number, String],
    required: true,
  },
  phones: {
    type: Array,
    default: () => [],
  },
  serviceId: {
    type: Number,
    default: null,
  },
  hasManyServices: {
    type: Boolean,
    default: false,
  },
});

const accountId = useMapGetter('getCurrentAccountId');
const days = ref(DEFAULT_RECURRENCE_DAYS);
const count = ref(0);
const conversations = ref([]);
const isLoading = ref(false);
const hasError = ref(false);
const showList = ref(false);
const onlyThisService = ref(true);

const filterByService = computed(
  () => props.hasManyServices && !!props.serviceId && onlyThisService.value
);

const level = computed(() => recurrenceLevel(count.value));

const load = async () => {
  isLoading.value = true;
  hasError.value = false;
  try {
    const { data } = await ConversationToolsAPI.recurrence(
      props.conversationId,
      days.value,
      {
        phones: props.phones,
        serviceId: filterByService.value ? props.serviceId : null,
      }
    );
    count.value = data.count;
    conversations.value = data.payload;
  } catch (error) {
    hasError.value = true;
  } finally {
    isLoading.value = false;
  }
};

const conversationLink = displayId =>
  frontendURL(`accounts/${accountId.value}/conversations/${displayId}`);

watch(
  [
    () => props.conversationId,
    days,
    () => props.phones.join(','),
    filterByService,
    () => props.serviceId,
  ],
  load,
  { immediate: true }
);
</script>

<template>
  <div
    class="flex flex-col gap-2 p-2.5 rounded-lg border border-n-weak bg-n-alpha-1"
  >
    <div class="flex items-center justify-between gap-2">
      <span class="flex items-center gap-1 text-label-small text-n-slate-11">
        {{ $t('RECURRENCE.TITLE') }}
        <HelpTip :text="$t('HELP_TIP.RECURRENCE')" />
      </span>
      <div class="flex gap-0.5">
        <button
          v-for="period in RECURRENCE_PERIODS"
          :key="period"
          type="button"
          class="px-1.5 py-px rounded text-xxs font-medium"
          :class="
            days === period
              ? 'bg-n-brand/15 text-n-brand'
              : 'text-n-slate-11 hover:bg-n-alpha-2'
          "
          @click="days = period"
        >
          {{ $t(`RECURRENCE.PERIODS.${period}`) }}
        </button>
      </div>
    </div>

    <div v-if="hasManyServices && serviceId" class="flex gap-0.5">
      <button
        v-for="option in [true, false]"
        :key="String(option)"
        type="button"
        class="px-1.5 py-px rounded text-xxs font-medium"
        :class="
          onlyThisService === option
            ? 'bg-n-brand/15 text-n-brand'
            : 'text-n-slate-11 hover:bg-n-alpha-2'
        "
        @click="onlyThisService = option"
      >
        {{
          option ? $t('RECURRENCE.SCOPE.SERVICE') : $t('RECURRENCE.SCOPE.ALL')
        }}
      </button>
    </div>

    <p v-if="hasError" class="mb-0 text-label-small text-n-ruby-11">
      {{ $t('RECURRENCE.ERROR') }}
    </p>
    <template v-else>
      <div class="h-1.5 rounded-full bg-n-alpha-2 overflow-hidden">
        <div
          class="h-full rounded-full transition-all duration-300"
          :class="[level.bar, { 'opacity-50': isLoading }]"
          :style="{ width: recurrenceBarWidth(count) }"
        />
      </div>
      <button
        type="button"
        class="flex items-center justify-between gap-2 text-start"
        :disabled="!count"
        @click="showList = !showList"
      >
        <span class="text-label-small font-medium" :class="level.text">
          {{ $t(`RECURRENCE.LEVELS.${level.key}`) }}
        </span>
        <span class="flex items-center gap-1 text-label-small text-n-slate-11">
          {{ $t('RECURRENCE.COUNT', { count }, count) }}
          <span
            v-if="count"
            class="size-3.5"
            :class="showList ? 'i-lucide-chevron-up' : 'i-lucide-chevron-down'"
          />
        </span>
      </button>
      <ul v-if="showList && count" class="flex flex-col gap-1 mb-0">
        <li v-for="item in conversations" :key="item.display_id">
          <router-link
            :to="conversationLink(item.display_id)"
            class="flex items-center justify-between gap-2 text-label-small text-n-slate-12 hover:underline"
          >
            <span class="truncate">
              {{
                $t('RECURRENCE.ITEM', {
                  id: item.display_id,
                  inbox: item.inbox_name,
                })
              }}
              <span v-if="item.phone" class="text-n-slate-11">
                {{ item.phone }}
              </span>
            </span>
            <span class="shrink-0 text-n-slate-11">
              {{ messageStamp(item.created_at, 'dd/MM/yy') }}
            </span>
          </router-link>
        </li>
      </ul>
    </template>
  </div>
</template>
