<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AppointmentsAPI from 'dashboard/api/appointments';
import ContactAPI from 'dashboard/api/contacts';
import { normalizeTypedPhone } from 'dashboard/helper/quickStart';
import {
  defaultDueDate,
  fromLocalInput,
  toLocalInput,
} from 'dashboard/helper/appointments';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Schedules (or edits) a return or future service. From a conversation the contact is the
// conversation's; from the Agendamentos page the agent searches a contact or registers a
// new one right there.
const emit = defineEmits(['saved']);

const DESCRIPTION_MAX_LENGTH = 500;
const SEARCH_DELAY_MS = 300;

const { t } = useI18n();
const dialogRef = ref(null);
const appointmentId = ref(null);
const conversation = ref(null);
const contact = ref(null);
const dueAt = ref('');
const description = ref('');
const hideUntilDue = ref(false);
const isSaving = ref(false);

// Contact search and new contact
const query = ref('');
const results = ref([]);
const isNewContact = ref(false);
const newName = ref('');
const newPhone = ref('');
let searchTimer = null;

const canHide = computed(() => conversation.value?.status === 'open');
const hasContact = computed(
  () =>
    Boolean(contact.value) ||
    (isNewContact.value && newName.value.trim() && newPhone.value.trim())
);
const canSave = computed(
  () =>
    hasContact.value &&
    Boolean(dueAt.value) &&
    Boolean(description.value.trim()) &&
    !isSaving.value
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
      results.value = (data.payload || []).slice(0, 6);
    } catch (error) {
      results.value = [];
    }
  }, SEARCH_DELAY_MS);
});

// options: { conversation } | { contact } | { appointment }
const open = (options = {}) => {
  const { appointment } = options;
  appointmentId.value = appointment?.id || null;
  conversation.value = options.conversation || null;
  contact.value =
    options.contact ||
    appointment?.contact ||
    options.conversation?.meta?.sender ||
    null;
  dueAt.value = toLocalInput(
    appointment ? new Date(appointment.due_at * 1000) : defaultDueDate()
  );
  description.value = appointment?.description || '';
  hideUntilDue.value = false;
  query.value = '';
  results.value = [];
  isNewContact.value = false;
  newName.value = '';
  newPhone.value = '';
  dialogRef.value.open();
};

const pickContact = picked => {
  contact.value = picked;
  query.value = '';
  results.value = [];
};

const createContact = async () => {
  const { data } = await ContactAPI.create({
    name: newName.value.trim(),
    phone_number: `+${normalizeTypedPhone(newPhone.value)}`,
  });
  return data.payload?.contact || data.payload || data;
};

const save = async () => {
  if (!canSave.value) return;
  isSaving.value = true;
  try {
    const attributes = {
      due_at: fromLocalInput(dueAt.value),
      description: description.value.trim(),
    };
    let saved;
    if (appointmentId.value) {
      ({ data: saved } = await AppointmentsAPI.update(
        appointmentId.value,
        attributes
      ));
    } else {
      const chosen = isNewContact.value ? await createContact() : contact.value;
      ({ data: saved } = await AppointmentsAPI.create({
        ...attributes,
        contact_id: chosen.id,
        conversation_id: conversation.value?.id,
        hide_until_due: canHide.value && hideUntilDue.value,
      }));
    }
    useAlert(t('APPOINTMENTS.SAVED'));
    emit('saved', saved);
    dialogRef.value.close();
  } catch (error) {
    useAlert(error?.response?.data?.message || t('APPOINTMENTS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="appointmentId ? $t('APPOINTMENTS.EDIT') : $t('APPOINTMENTS.NEW')"
    :confirm-button-label="$t('APPOINTMENTS.SAVE')"
    :disable-confirm-button="!canSave"
    :is-loading="isSaving"
    @confirm="save"
  >
    <div class="flex flex-col gap-4">
      <div class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('APPOINTMENTS.CONTACT') }}
        </span>
        <div
          v-if="contact"
          class="flex items-center justify-between gap-2 px-3 py-2 rounded-lg bg-n-alpha-1"
        >
          <span class="text-body-main text-n-slate-12 truncate">
            {{ contact.name }}
            <span class="text-n-slate-11">{{ contact.phone_number }}</span>
          </span>
          <button
            v-if="!conversation && !appointmentId"
            type="button"
            class="text-label-small text-n-blue-11 hover:underline"
            @click="contact = null"
          >
            {{ $t('APPOINTMENTS.CHANGE') }}
          </button>
        </div>
        <template v-else-if="!isNewContact">
          <input
            v-model="query"
            type="search"
            class="!mb-0"
            :placeholder="$t('APPOINTMENTS.SEARCH_CONTACT')"
          />
          <ul
            v-if="results.length"
            class="flex flex-col m-0 p-1 list-none rounded-lg outline outline-1 -outline-offset-1 outline-n-weak"
          >
            <li v-for="item in results" :key="item.id">
              <button
                type="button"
                class="w-full px-3 py-1.5 rounded-md text-start hover:bg-n-alpha-1 text-body-main text-n-slate-12"
                @click="pickContact(item)"
              >
                {{ item.name }}
                <span class="text-n-slate-11">{{ item.phone_number }}</span>
              </button>
            </li>
          </ul>
          <button
            type="button"
            class="self-start text-label-small text-n-blue-11 hover:underline"
            @click="isNewContact = true"
          >
            {{ $t('APPOINTMENTS.NEW_CONTACT') }}
          </button>
        </template>
        <div v-else class="grid grid-cols-1 sm:grid-cols-2 gap-2">
          <input
            v-model="newName"
            type="text"
            class="!mb-0"
            :placeholder="$t('APPOINTMENTS.NEW_CONTACT_NAME')"
          />
          <input
            v-model="newPhone"
            type="tel"
            class="!mb-0"
            :placeholder="$t('APPOINTMENTS.NEW_CONTACT_PHONE')"
          />
          <button
            type="button"
            class="self-start text-label-small text-n-blue-11 hover:underline"
            @click="isNewContact = false"
          >
            {{ $t('APPOINTMENTS.SEARCH_INSTEAD') }}
          </button>
        </div>
      </div>

      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('APPOINTMENTS.WHEN') }}
        <input v-model="dueAt" type="datetime-local" class="!mb-0" />
      </label>

      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('APPOINTMENTS.DESCRIPTION') }}
        <textarea
          v-model="description"
          rows="3"
          class="!mb-0"
          :maxlength="DESCRIPTION_MAX_LENGTH"
          :placeholder="$t('APPOINTMENTS.DESCRIPTION_PLACEHOLDER')"
        />
      </label>

      <label
        v-if="canHide && !appointmentId"
        class="flex items-center gap-2 text-label-small text-n-slate-12"
      >
        <input v-model="hideUntilDue" type="checkbox" class="!m-0" />
        {{ $t('APPOINTMENTS.HIDE_UNTIL_DUE') }}
      </label>
    </div>
  </Dialog>
</template>
