<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { vOnClickOutside } from '@vueuse/components';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import NextButton from 'dashboard/components-next/button/Button.vue';
import ContactCardDialog from './ContactCardDialog.vue';
import { buildInteractivePayload } from 'dashboard/components/widgets/conversation/tools/interactiveMessage';

// ⋮ next to emoji, attach, audio and signature, as in ZPRO: quick WhatsApp sends that
// need no typing. New options go in the items list.
const props = defineProps({
  conversationId: { type: [Number, String], required: true },
});

const { t } = useI18n();
// The account record with its settings; the login's account list has no settings
const { currentAccount } = useAccount();

const isOpen = ref(false);
const isSending = ref(false);
const contactDialogRef = ref(null);

const stores = computed(
  () => currentAccount.value?.settings?.store_locations || []
);

const close = () => {
  isOpen.value = false;
};

const send = async payload => {
  close();
  isSending.value = true;
  try {
    await ConversationToolsAPI.sendInteractive(props.conversationId, payload);
  } catch (error) {
    useAlert(error?.response?.data?.error || t('COMPOSER_EXTRAS.ERROR'));
  } finally {
    isSending.value = false;
  }
};

const requestLocation = () =>
  send(
    buildInteractivePayload('location_request', {
      body: t('COMPOSER_EXTRAS.LOCATION_REQUEST_TEXT'),
    })
  );

const sendStore = store =>
  send(
    buildInteractivePayload('location', {
      latitude: store.latitude,
      longitude: store.longitude,
      name: store.name,
      address: store.address || '',
    })
  );

const openContactCard = () => {
  close();
  contactDialogRef.value.open();
};
</script>

<template>
  <div v-on-click-outside="close" class="relative">
    <NextButton
      v-tooltip.top-end="$t('COMPOSER_EXTRAS.BUTTON')"
      icon="i-ph-dots-three-vertical-bold"
      slate
      faded
      sm
      :is-loading="isSending"
      @click="isOpen = !isOpen"
    />
    <div
      v-if="isOpen"
      class="absolute bottom-full mb-2 start-0 z-30 w-64 p-1 rounded-xl bg-n-solid-1 shadow-lg outline outline-1 outline-n-weak"
    >
      <button
        type="button"
        class="flex items-center gap-2 w-full px-3 py-2 rounded-lg text-start text-body-main text-n-slate-12 hover:bg-n-alpha-2"
        @click="requestLocation"
      >
        <span class="i-lucide-map-pin-plus size-4 text-n-slate-11" />
        {{ $t('COMPOSER_EXTRAS.REQUEST_LOCATION') }}
      </button>
      <template v-if="stores.length">
        <button
          v-for="store in stores"
          :key="store.name"
          type="button"
          class="flex items-center gap-2 w-full px-3 py-2 rounded-lg text-start text-body-main text-n-slate-12 hover:bg-n-alpha-2"
          @click="sendStore(store)"
        >
          <span class="i-lucide-store size-4 flex-shrink-0 text-n-slate-11" />
          <span class="truncate">
            {{
              stores.length > 1
                ? $t('COMPOSER_EXTRAS.STORE_NAMED', { name: store.name })
                : $t('COMPOSER_EXTRAS.STORE')
            }}
          </span>
        </button>
      </template>
      <p v-else class="px-3 py-2 mb-0 text-label-small text-n-slate-10">
        {{ $t('COMPOSER_EXTRAS.NO_STORE') }}
      </p>
      <button
        type="button"
        class="flex items-center gap-2 w-full px-3 py-2 rounded-lg text-start text-body-main text-n-slate-12 hover:bg-n-alpha-2"
        @click="openContactCard"
      >
        <span class="i-lucide-contact size-4 text-n-slate-11" />
        {{ $t('COMPOSER_EXTRAS.CONTACT') }}
      </button>
    </div>
    <ContactCardDialog ref="contactDialogRef" @send="card => send(card)" />
  </div>
</template>
