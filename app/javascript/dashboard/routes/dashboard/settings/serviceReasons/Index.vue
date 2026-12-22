<script setup>
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import ServiceReasonsAPI from 'dashboard/api/serviceReasons';
import BaseSettingsHeader from '../components/BaseSettingsHeader.vue';
import SettingsLayout from '../SettingsLayout.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import ReasonForm from './ReasonForm.vue';

// "Motivos de atendimento": the list the AI agents pick from when they transfer or close a
// conversation; each reason says which team, label and HubSoft type KzChat applies
const { t } = useI18n();
const store = useStore();

const teams = useMapGetter('teams/getTeams');
const labels = useMapGetter('labels/getLabels');

const reasons = ref([]);
const ticketTypes = ref([]);
const orderTypes = ref([]);
const editing = ref(null);
const isLoading = ref(false);
const isSaving = ref(false);
const isImporting = ref(false);

const nameIn = (list, id) =>
  list.find(type => Number(type.id) === Number(id))?.name || id;

const sortedReasons = computed(() =>
  [...reasons.value].sort((a, b) => a.name.localeCompare(b.name))
);

const errorOf = error =>
  error?.response?.data?.message ||
  error?.response?.data?.error ||
  t('SERVICE_REASONS.ERROR');

const load = async () => {
  const { data } = await ServiceReasonsAPI.get();
  reasons.value = data.payload;
};

// Without HubSoft (or a list it refuses) the IDs are typed in
const loadHubsoftOptions = async () => {
  try {
    const { data } = await ServiceReasonsAPI.hubsoftOptions();
    ticketTypes.value = data.ticket_types;
    orderTypes.value = data.order_types;
  } catch {
    ticketTypes.value = [];
    orderTypes.value = [];
  }
};

const save = async values => {
  isSaving.value = true;
  try {
    if (editing.value.id) {
      await ServiceReasonsAPI.update(editing.value.id, {
        service_reason: values,
      });
    } else {
      await ServiceReasonsAPI.create({ service_reason: values });
    }
    editing.value = null;
    useAlert(t('SERVICE_REASONS.SAVED'));
    store.dispatch('labels/get');
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isSaving.value = false;
  }
};

const remove = async reason => {
  // eslint-disable-next-line no-alert
  if (
    !window.confirm(t('SERVICE_REASONS.DELETE_CONFIRM', { name: reason.name }))
  )
    return;
  try {
    await ServiceReasonsAPI.delete(reason.id);
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  }
};

const importTemplate = async () => {
  isImporting.value = true;
  try {
    const { data } = await ServiceReasonsAPI.importTemplate();
    useAlert(t('SERVICE_REASONS.IMPORTED', { count: data.created }));
    store.dispatch('labels/get');
    await load();
  } catch (error) {
    useAlert(errorOf(error));
  } finally {
    isImporting.value = false;
  }
};

onMounted(async () => {
  isLoading.value = true;
  try {
    store.dispatch('teams/get');
    store.dispatch('labels/get');
    await Promise.all([load(), loadHubsoftOptions()]);
  } finally {
    isLoading.value = false;
  }
});
</script>

<template>
  <SettingsLayout :is-loading="isLoading" :no-records-found="false">
    <template #header>
      <BaseSettingsHeader
        :title="$t('SERVICE_REASONS.TITLE')"
        :description="$t('SERVICE_REASONS.DESCRIPTION')"
      >
        <template #actions>
          <HelpTip
            :title="$t('SERVICE_REASONS.HELP_TITLE')"
            :text="$t('SERVICE_REASONS.HELP')"
          />
          <Button
            variant="faded"
            color="slate"
            :label="$t('SERVICE_REASONS.IMPORT')"
            :is-loading="isImporting"
            @click="importTemplate"
          />
          <Button
            :label="$t('SERVICE_REASONS.NEW')"
            icon="i-lucide-plus"
            @click="editing = {}"
          />
        </template>
      </BaseSettingsHeader>
    </template>
    <template #body>
      <div class="flex flex-col gap-3">
        <ReasonForm
          v-if="editing && !editing.id"
          :reason="editing"
          :teams="teams"
          :labels="labels"
          :ticket-types="ticketTypes"
          :order-types="orderTypes"
          :is-saving="isSaving"
          @save="save"
          @cancel="editing = null"
        />

        <p v-if="!reasons.length" class="text-body-main text-n-slate-11">
          {{ $t('SERVICE_REASONS.EMPTY') }}
        </p>

        <template v-for="reason in sortedReasons" :key="reason.id">
          <ReasonForm
            v-if="editing?.id === reason.id"
            :reason="editing"
            :teams="teams"
            :labels="labels"
            :ticket-types="ticketTypes"
            :order-types="orderTypes"
            :is-saving="isSaving"
            @save="save"
            @cancel="editing = null"
          />
          <div
            v-else
            class="flex items-start gap-3 p-4 rounded-xl outline outline-1 outline-n-weak bg-n-solid-1"
            :class="{ 'opacity-60': !reason.active }"
          >
            <div class="flex flex-col flex-1 min-w-0 gap-1">
              <div class="flex flex-wrap items-center gap-2">
                <code class="text-label text-n-slate-12">{{
                  reason.name
                }}</code>
                <span
                  class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
                >
                  {{ reason.team_name || $t('SERVICE_REASONS.FORM.NO_TEAM') }}
                </span>
                <span
                  v-if="reason.priority"
                  class="px-1.5 py-0.5 rounded-md text-label-small"
                  :class="
                    ['urgent', 'high'].includes(reason.priority)
                      ? 'bg-n-ruby-3 text-n-ruby-11'
                      : 'bg-n-amber-3 text-n-amber-11'
                  "
                >
                  {{
                    $t(
                      `CONVERSATION.PRIORITY.OPTIONS.${reason.priority.toUpperCase()}`
                    )
                  }}
                </span>
                <span
                  v-if="reason.auto_close"
                  class="px-1.5 py-0.5 rounded-md text-label-small bg-n-teal-3 text-n-teal-11"
                >
                  {{ $t('SERVICE_REASONS.FORM.AUTO_CLOSE') }}
                </span>
                <span
                  v-if="!reason.active"
                  class="px-1.5 py-0.5 rounded-md text-label-small bg-n-alpha-2 text-n-slate-11"
                >
                  {{ $t('SERVICE_REASONS.INACTIVE') }}
                </span>
              </div>
              <span class="text-body-main text-n-slate-11">
                {{ reason.description }}
              </span>
              <span
                v-if="reason.instructions"
                class="text-label-small text-n-slate-11"
              >
                <strong>{{ $t('SERVICE_REASONS.FORM.INSTRUCTIONS') }}:</strong>
                {{ reason.instructions }}
              </span>
              <span
                v-if="reason.hubsoft_ticket_type_id"
                class="text-label-small text-n-slate-11"
              >
                {{
                  $t('SERVICE_REASONS.HUBSOFT_LINE', {
                    type: nameIn(ticketTypes, reason.hubsoft_ticket_type_id),
                    order: reason.hubsoft_order_type_id
                      ? nameIn(orderTypes, reason.hubsoft_order_type_id)
                      : '—',
                  })
                }}
              </span>
            </div>
            <div class="flex gap-1">
              <Button
                icon="i-lucide-pencil"
                variant="ghost"
                color="slate"
                size="sm"
                @click="editing = reason"
              />
              <Button
                icon="i-lucide-trash-2"
                variant="ghost"
                color="ruby"
                size="sm"
                @click="remove(reason)"
              />
            </div>
          </div>
        </template>
      </div>
    </template>
  </SettingsLayout>
</template>
