<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useSoftphone } from 'dashboard/composables/useSoftphone';
import { customerCallOptions } from 'dashboard/helper/softphone';
import Button from 'dashboard/components-next/button/Button.vue';

// Calls a customer through the agent's PBX extension. When the PBX has the route to the
// customers' WhatsApp and the conversation's number has its route, the agent picks the phone line or WhatsApp; otherwise it dials the
// phone line right away. Shown to agents with an extension, disabled while it is offline.
const props = defineProps({
  phone: {
    type: String,
    default: '',
  },
  label: {
    type: String,
    default: '',
  },
  // PBX route of the conversation's WhatsApp number, set in the inbox settings
  whatsappRoute: {
    type: String,
    default: '',
  },
  // Icon button of the conversation header, in the style of its other shortcuts
  header: {
    type: Boolean,
    default: false,
  },
});

const { t } = useI18n();
const { isConfigured, isRegistered, settings, call } = useSoftphone();
const showMenu = ref(false);

const routeLabels = computed(() => ({
  PHONE: t('SOFTPHONE.CALL_ROUTES.PHONE'),
  WHATSAPP: t('SOFTPHONE.CALL_ROUTES.WHATSAPP'),
}));
const options = computed(() =>
  customerCallOptions(
    props.phone,
    settings.value?.whatsapp_route_enabled ? props.whatsappRoute : ''
  ).map(option => ({ ...option, label: routeLabels.value[option.key] }))
);
const tooltip = computed(() =>
  isRegistered.value
    ? t('SOFTPHONE.CALL_CONTACT')
    : t('SOFTPHONE.STATUS.DISCONNECTED')
);

const dial = number => {
  showMenu.value = false;
  call(number);
};

const onClick = () => {
  if (!isRegistered.value || !options.value.length) return;
  if (options.value.length === 1) {
    dial(options.value[0].number);
    return;
  }
  showMenu.value = !showMenu.value;
};
</script>

<template>
  <span v-on-clickaway="() => (showMenu = false)" class="relative inline-flex">
    <template v-if="isConfigured && options.length">
      <button
        v-if="header"
        v-tooltip.bottom="tooltip"
        type="button"
        class="grid place-content-center size-8 rounded-lg text-n-teal-11 hover:bg-n-alpha-2 disabled:opacity-40 disabled:cursor-not-allowed"
        :class="{ 'bg-n-alpha-2': showMenu }"
        :disabled="!isRegistered"
        :aria-label="tooltip"
        @click.stop="onClick"
      >
        <span class="size-4 i-lucide-phone-outgoing" />
      </button>
      <Button
        v-else
        v-tooltip.top="label ? null : tooltip"
        :label="label"
        icon="i-lucide-phone-outgoing"
        teal
        :faded="!label"
        :ghost="!label"
        :disabled="!isRegistered"
        xs
        @click.stop="onClick"
      />
    </template>
    <div
      v-if="showMenu"
      class="absolute z-30 top-full mt-1 end-0 flex flex-col gap-0.5 p-1 min-w-56 rounded-xl border border-n-weak bg-n-solid-2 shadow-lg"
    >
      <button
        v-for="option in options"
        :key="option.key"
        type="button"
        class="flex items-center gap-2 px-2 py-1.5 rounded-lg text-sm text-start text-n-slate-12 hover:bg-n-alpha-2"
        @click.stop="dial(option.number)"
      >
        <span class="size-4 flex-shrink-0" :class="option.icon" />
        <span class="flex flex-col">
          {{ option.label }}
          <span class="text-label-small text-n-slate-11 tabular-nums">
            {{ option.number }}
          </span>
        </span>
      </button>
    </div>
  </span>
</template>
