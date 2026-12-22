<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useAccount } from 'dashboard/composables/useAccount';
import { STANDARD_MESSAGE_VARIABLES } from 'dashboard/helper/standardMessages';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import StoreLocations from './StoreLocations.vue';

// "Mensagens padrão": the greeting (sent on "Iniciar atendimento", optionally left in the
// reply box on "Assumir") and the closing message used when closing with a farewell
const MESSAGES = ['greeting_message', 'closing_message'];

const { t } = useI18n();
const { currentAccount, updateAccount } = useAccount();

const values = ref({});
// Taking from Espera or Automação leaves the greeting in the reply box for the agent to send
const greetingOnTake = ref(false);
const isSaving = ref(false);

const load = account => {
  values.value = Object.fromEntries(
    MESSAGES.map(key => [key, account?.settings?.[key] || ''])
  );
  greetingOnTake.value = account?.settings?.greeting_on_take === true;
};
load(currentAccount.value);
watch(currentAccount, load);

const variableLabel = variable => `{${variable}}`;
// The placeholders show the variables themselves, so they are passed as their own labels
const variableLabels = Object.fromEntries(
  STANDARD_MESSAGE_VARIABLES.map(variable => [
    variable,
    variableLabel(variable),
  ])
);

const addVariable = (key, variable) => {
  const current = values.value[key];
  const separator = current && !current.endsWith(' ') ? ' ' : '';
  values.value[key] = `${current}${separator}${variableLabel(variable)}`;
};

const save = async () => {
  isSaving.value = true;
  try {
    await updateAccount(
      {
        ...Object.fromEntries(
          MESSAGES.map(key => [key, values.value[key].trim() || null])
        ),
        greeting_on_take: greetingOnTake.value,
      },
      { silent: true }
    );
    useAlert(t('STANDARD_MESSAGES.SAVED'));
  } catch (error) {
    useAlert(t('STANDARD_MESSAGES.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <SettingsLayout :is-loading="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('STANDARD_MESSAGES.TITLE')"
        :description="$t('STANDARD_MESSAGES.DESCRIPTION')"
        feature-name="canned_responses"
      />
    </template>
    <template #body>
      <div class="flex flex-col gap-5 w-full">
        <div
          v-for="key in MESSAGES"
          :key="key"
          class="flex flex-col gap-2 px-5 py-4 outline-1 outline outline-n-container rounded-xl bg-n-solid-2"
        >
          <h3 class="text-heading-2 text-n-slate-12">
            {{ $t(`STANDARD_MESSAGES.${key.toUpperCase()}.TITLE`) }}
          </h3>
          <p class="mb-0 text-body-para text-n-slate-11">
            {{ $t(`STANDARD_MESSAGES.${key.toUpperCase()}.NOTE`) }}
          </p>
          <textarea
            v-model="values[key]"
            rows="3"
            maxlength="1000"
            class="!mb-0"
            :placeholder="
              $t(
                `STANDARD_MESSAGES.${key.toUpperCase()}.PLACEHOLDER`,
                variableLabels
              )
            "
          />
          <div class="flex flex-wrap items-center gap-1.5">
            <span class="text-label-small text-n-slate-11">
              {{ $t('STANDARD_MESSAGES.VARIABLES') }}
            </span>
            <button
              v-for="variable in STANDARD_MESSAGE_VARIABLES"
              :key="variable"
              v-tooltip.top="$t(`STANDARD_MESSAGES.VARIABLE_HINTS.${variable}`)"
              type="button"
              class="px-2 py-0.5 rounded-md bg-n-alpha-2 text-n-slate-12 text-label-small hover:bg-n-alpha-3"
              @click="addVariable(key, variable)"
            >
              {{ variableLabel(variable) }}
            </button>
          </div>
          <label
            v-if="key === 'greeting_message'"
            class="flex items-center gap-2 mt-1 text-body-main text-n-slate-12"
          >
            <Switch v-model="greetingOnTake" />
            {{ $t('STANDARD_MESSAGES.GREETING_ON_TAKE') }}
            <span
              v-tooltip.top="$t('STANDARD_MESSAGES.GREETING_ON_TAKE_HELP')"
              class="i-lucide-circle-help size-3.5 text-n-slate-10"
            />
          </label>
        </div>
        <div>
          <Button
            :label="$t('STANDARD_MESSAGES.SAVE')"
            :is-loading="isSaving"
            @click="save"
          />
        </div>
        <StoreLocations />
      </div>
    </template>
  </SettingsLayout>
</template>
