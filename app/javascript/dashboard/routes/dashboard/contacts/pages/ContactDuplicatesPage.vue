<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import ContactDuplicatesAPI from 'dashboard/api/contactDuplicates';
import AccountActionsAPI from 'dashboard/api/accountActions';
import { dynamicTime } from 'shared/helpers/timeHelper';
import SettingsLayout from 'dashboard/routes/dashboard/settings/SettingsLayout.vue';
import BaseSettingsHeader from 'dashboard/routes/dashboard/settings/components/BaseSettingsHeader.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// "Possíveis duplicados": contacts saved with and without the ninth digit or with the same
// e-mail. Each group is merged into the contact chosen to stay (by default the number in
// the form WhatsApp uses), with its conversations, notes and channels.
const { t } = useI18n();

const groups = ref([]);
const isLoading = ref(true);
const isMergingAll = ref(false);
const mergingKey = ref(null);
const keepIds = ref({});

const groupKey = group => group.contacts.map(contact => contact.id).join('-');

const defaultKeepId = group =>
  (group.contacts.find(contact => contact.whatsapp_form) || group.contacts[0])
    .id;

const ninthDigitCount = computed(
  () => groups.value.filter(group => group.reason === 'ninth_digit').length
);

const fetchGroups = async () => {
  isLoading.value = true;
  try {
    const { data } = await ContactDuplicatesAPI.get();
    groups.value = data;
    keepIds.value = Object.fromEntries(
      data.map(group => [groupKey(group), defaultKeepId(group)])
    );
  } catch (error) {
    useAlert(t('CONTACT_DUPLICATES.ERROR'));
  } finally {
    isLoading.value = false;
  }
};

const mergeGroup = async group => {
  const key = groupKey(group);
  const keepId = keepIds.value[key];
  mergingKey.value = key;
  try {
    // One after another: each merge moves conversations into the kept contact
    await group.contacts
      .filter(contact => contact.id !== keepId)
      .reduce(
        (previous, contact) =>
          previous.then(() => AccountActionsAPI.merge(keepId, contact.id)),
        Promise.resolve()
      );
    groups.value = groups.value.filter(item => groupKey(item) !== key);
    useAlert(t('CONTACT_DUPLICATES.MERGED'));
  } catch (error) {
    useAlert(t('CONTACT_DUPLICATES.ERROR'));
  } finally {
    mergingKey.value = null;
  }
};

const mergeAllNinthDigit = async () => {
  isMergingAll.value = true;
  try {
    const { data } = await ContactDuplicatesAPI.mergeNinthDigit();
    useAlert(t('CONTACT_DUPLICATES.MERGED_ALL', { count: data.merged }));
    await fetchGroups();
  } catch (error) {
    useAlert(t('CONTACT_DUPLICATES.ERROR'));
  } finally {
    isMergingAll.value = false;
  }
};

onMounted(fetchGroups);
</script>

<template>
  <div class="w-full h-full overflow-y-auto">
    <SettingsLayout
      :is-loading="isLoading"
      :no-records-found="!groups.length"
      :no-records-message="$t('CONTACT_DUPLICATES.EMPTY')"
    >
      <template #header>
        <BaseSettingsHeader
          :title="$t('CONTACT_DUPLICATES.TITLE')"
          :description="$t('CONTACT_DUPLICATES.DESCRIPTION')"
        >
          <template #actions>
            <Button
              v-if="ninthDigitCount"
              :label="
                $t('CONTACT_DUPLICATES.MERGE_ALL', { count: ninthDigitCount })
              "
              icon="i-lucide-merge"
              size="sm"
              :is-loading="isMergingAll"
              @click="mergeAllNinthDigit"
            />
          </template>
        </BaseSettingsHeader>
      </template>
      <template #body>
        <ul class="flex flex-col gap-3 m-0 p-0 list-none">
          <li
            v-for="group in groups"
            :key="groupKey(group)"
            class="flex flex-col gap-2 p-4 rounded-xl outline outline-1 -outline-offset-1 outline-n-weak bg-n-solid-2"
          >
            <span class="text-label-small font-medium text-n-slate-11">
              {{
                group.reason === 'email'
                  ? $t('CONTACT_DUPLICATES.REASON_EMAIL')
                  : $t('CONTACT_DUPLICATES.REASON_NINTH_DIGIT')
              }}
            </span>
            <label
              v-for="contact in group.contacts"
              :key="contact.id"
              class="flex items-center gap-3 px-3 py-2 rounded-lg cursor-pointer outline outline-1 -outline-offset-1"
              :class="
                keepIds[groupKey(group)] === contact.id
                  ? 'outline-n-blue-6 bg-n-blue-2'
                  : 'outline-n-weak'
              "
            >
              <input
                v-model="keepIds[groupKey(group)]"
                type="radio"
                class="!m-0"
                :name="groupKey(group)"
                :value="contact.id"
              />
              <span class="flex flex-col flex-1 min-w-0">
                <span class="text-body-main text-n-slate-12 truncate">
                  {{ contact.name || contact.phone_number }}
                </span>
                <span class="text-label-small text-n-slate-11 truncate">
                  {{
                    [contact.phone_number, contact.email]
                      .filter(Boolean)
                      .join(' · ')
                  }}
                </span>
              </span>
              <span class="text-label-small text-n-slate-11 text-end">
                {{
                  $t('CONTACT_DUPLICATES.CONVERSATIONS', {
                    count: contact.conversations_count,
                  })
                }}
                <template v-if="contact.last_activity_at">
                  <br />
                  {{ dynamicTime(contact.last_activity_at) }}
                </template>
              </span>
            </label>
            <div class="flex items-center justify-between gap-2">
              <span class="text-label-small text-n-slate-10">
                {{ $t('CONTACT_DUPLICATES.KEEP_NOTE') }}
              </span>
              <Button
                :label="$t('CONTACT_DUPLICATES.MERGE')"
                size="sm"
                faded
                :is-loading="mergingKey === groupKey(group)"
                @click="mergeGroup(group)"
              />
            </div>
          </li>
        </ul>
      </template>
    </SettingsLayout>
  </div>
</template>
