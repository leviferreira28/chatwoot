<script setup>
import { computed, ref, watch } from 'vue';
import ContactAPI from 'dashboard/api/contacts';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Contact card to send on WhatsApp: pick a saved contact or type a name and number
const emit = defineEmits(['send']);

const SEARCH_DELAY_MS = 300;
const MAX_RESULTS = 6;
const MIN_PHONE_DIGITS = 10;

const dialogRef = ref(null);
const query = ref('');
const results = ref([]);
const name = ref('');
const phone = ref('');
let searchTimer = null;

const isReady = computed(
  () =>
    name.value.trim() &&
    phone.value.replace(/\D/g, '').length >= MIN_PHONE_DIGITS
);

watch(query, value => {
  clearTimeout(searchTimer);
  if (value.trim().length < 2) {
    results.value = [];
    return;
  }
  searchTimer = setTimeout(async () => {
    try {
      const { data } = await ContactAPI.search(value.trim());
      results.value = data.payload
        .filter(contact => contact.phone_number)
        .slice(0, MAX_RESULTS);
    } catch (error) {
      results.value = [];
    }
  }, SEARCH_DELAY_MS);
});

const pick = contact => {
  name.value = contact.name;
  phone.value = contact.phone_number;
  query.value = '';
  results.value = [];
};

const open = () => {
  query.value = '';
  name.value = '';
  phone.value = '';
  results.value = [];
  dialogRef.value.open();
};

const confirm = () => {
  const card = { type: 'contact', name: name.value.trim(), phone: phone.value };
  emit('send', {
    content: `${card.name}\n${card.phone}`,
    contentType: 'text',
    contentAttributes: { kz_interactive: card },
  });
  dialogRef.value.close();
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('COMPOSER_EXTRAS.CONTACT_DIALOG.TITLE')"
    :description="$t('COMPOSER_EXTRAS.CONTACT_DIALOG.DESCRIPTION')"
    :confirm-button-label="$t('COMPOSER_EXTRAS.CONTACT_DIALOG.SEND')"
    :disable-confirm-button="!isReady"
    width="md"
    @confirm="confirm"
  >
    <div class="flex flex-col gap-3">
      <div class="relative">
        <input
          v-model="query"
          class="!mb-0"
          :placeholder="$t('COMPOSER_EXTRAS.CONTACT_DIALOG.SEARCH')"
        />
        <ul
          v-if="results.length"
          class="absolute inset-x-0 top-full z-10 mt-1 p-1 rounded-lg bg-n-solid-1 shadow-lg outline outline-1 outline-n-weak"
        >
          <li v-for="contact in results" :key="contact.id">
            <button
              type="button"
              class="flex justify-between w-full gap-2 px-3 py-1.5 rounded-md text-start hover:bg-n-alpha-2"
              @click="pick(contact)"
            >
              <span class="truncate text-n-slate-12">{{ contact.name }}</span>
              <span class="text-n-slate-10 tabular-nums">
                {{ contact.phone_number }}
              </span>
            </button>
          </li>
        </ul>
      </div>
      <input
        v-model="name"
        class="!mb-0"
        maxlength="100"
        :placeholder="$t('COMPOSER_EXTRAS.CONTACT_DIALOG.NAME')"
      />
      <input
        v-model="phone"
        class="!mb-0"
        maxlength="25"
        :placeholder="$t('COMPOSER_EXTRAS.CONTACT_DIALOG.PHONE')"
      />
    </div>
  </Dialog>
</template>
