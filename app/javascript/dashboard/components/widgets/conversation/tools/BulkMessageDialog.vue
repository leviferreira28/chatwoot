<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { useConversationFolders } from 'dashboard/composables/useConversationFolders';
import BulkMessagesAPI from 'dashboard/api/bulkMessages';
import { STANDARD_MESSAGE_VARIABLES } from 'dashboard/helper/standardMessages';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Mensagem em massa: one message to the conversations in progress that match the filters,
// or to the conversations selected in the list (open(ids)), without the filters. A folder
// ("Minhas pastas") replaces whose they are: open(null, folderId) starts on that folder.
// The count comes from the server, which leaves out conversations whose WhatsApp window
// is closed and spaces the sends out.
const { t } = useI18n();
const { isAdmin } = useAdmin();
const agents = useMapGetter('agents/getAgents');
const allTeams = useMapGetter('teams/getTeams');
const inboxes = useMapGetter('inboxes/getUsableInboxes');
const { folders, loadOnce: loadFolders } = useConversationFolders();

const PREVIEW_DELAY_MS = 400;
const HOLD_OPTIONS = ['include', 'only', 'exclude'];

const dialogRef = ref(null);
const filters = ref({});
const content = ref('');
const preview = ref(null);
const isLoadingPreview = ref(false);
const isSending = ref(false);
let previewTimer = null;

const teams = computed(() =>
  allTeams.value.filter(team => isAdmin.value || team.is_member)
);
const startableInboxes = computed(() =>
  inboxes.value.filter(inbox => !inbox.hybrid_transport && !inbox.inactive_at)
);
const canSend = computed(
  () => content.value.trim() && preview.value?.reachable > 0 && !isSending.value
);

const loadPreview = () => {
  clearTimeout(previewTimer);
  previewTimer = setTimeout(async () => {
    isLoadingPreview.value = true;
    try {
      const { data } = await BulkMessagesAPI.preview(filters.value);
      preview.value = data;
    } catch (error) {
      preview.value = null;
    } finally {
      isLoadingPreview.value = false;
    }
  }, PREVIEW_DELAY_MS);
};

watch(filters, loadPreview, { deep: true });

const isSelection = computed(() => Boolean(filters.value.ids));

const open = (ids = null, folderId = null) => {
  loadFolders();
  filters.value = ids
    ? { ids }
    : {
        assignee: 'me',
        folder_id: folderId ? Number(folderId) : '',
        team_id: '',
        inbox_id: '',
        callback: false,
        hold: 'include',
      };
  content.value = '';
  preview.value = null;
  dialogRef.value.open();
};

const variableLabel = variable => `{${variable}}`;
const addVariable = variable => {
  const separator = content.value && !content.value.endsWith(' ') ? ' ' : '';
  content.value = `${content.value}${separator}${variableLabel(variable)}`;
};

const send = async () => {
  if (!canSend.value) return;
  isSending.value = true;
  try {
    const { data } = await BulkMessagesAPI.send(
      filters.value,
      content.value.trim()
    );
    useAlert(t('BULK_MESSAGE.QUEUED', { count: data.queued }));
    dialogRef.value.close();
  } catch (error) {
    useAlert(error?.response?.data?.error || t('BULK_MESSAGE.ERROR'));
  } finally {
    isSending.value = false;
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('BULK_MESSAGE.TITLE')"
    :description="$t('BULK_MESSAGE.DESCRIPTION')"
    :confirm-button-label="
      $t('BULK_MESSAGE.CONFIRM', { count: preview?.reachable || 0 })
    "
    :disable-confirm-button="!canSend"
    :is-loading="isSending"
    width="lg"
    @confirm="send"
  >
    <div class="flex flex-col gap-3">
      <p v-if="isSelection" class="mb-0 text-body-para text-n-slate-11">
        {{ $t('BULK_MESSAGE.SELECTED', { count: filters.ids.length }) }}
      </p>
      <div v-else class="grid grid-cols-1 sm:grid-cols-2 gap-3">
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('BULK_MESSAGE.FILTERS.FOLDER') }}
          <select v-model="filters.folder_id" class="!mb-0">
            <option value="">{{ $t('BULK_MESSAGE.FILTERS.NO_FOLDER') }}</option>
            <option
              v-for="folder in folders"
              :key="folder.id"
              :value="folder.id"
            >
              {{ folder.name }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('BULK_MESSAGE.FILTERS.ASSIGNEE') }}
          <select
            v-model="filters.assignee"
            class="!mb-0"
            :disabled="!isAdmin || Boolean(filters.folder_id)"
          >
            <option value="me">{{ $t('BULK_MESSAGE.FILTERS.MINE') }}</option>
            <template v-if="isAdmin">
              <option value="all">{{ $t('BULK_MESSAGE.FILTERS.ALL') }}</option>
              <option
                v-for="agent in agents"
                :key="agent.id"
                :value="String(agent.id)"
              >
                {{ agent.available_name || agent.name }}
              </option>
            </template>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('BULK_MESSAGE.FILTERS.TEAM') }}
          <select v-model="filters.team_id" class="!mb-0">
            <option value="">{{ $t('BULK_MESSAGE.FILTERS.ANY') }}</option>
            <option v-for="team in teams" :key="team.id" :value="team.id">
              {{ team.name }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('BULK_MESSAGE.FILTERS.INBOX') }}
          <select v-model="filters.inbox_id" class="!mb-0">
            <option value="">{{ $t('BULK_MESSAGE.FILTERS.ANY') }}</option>
            <option
              v-for="inbox in startableInboxes"
              :key="inbox.id"
              :value="inbox.id"
            >
              {{ inbox.name }}
            </option>
          </select>
        </label>
        <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
          {{ $t('BULK_MESSAGE.FILTERS.HOLD') }}
          <select v-model="filters.hold" class="!mb-0">
            <option
              v-for="option in HOLD_OPTIONS"
              :key="option"
              :value="option"
            >
              {{
                $t(`BULK_MESSAGE.FILTERS.HOLD_OPTIONS.${option.toUpperCase()}`)
              }}
            </option>
          </select>
        </label>
      </div>
      <label
        v-if="!isSelection"
        class="flex items-center gap-2 text-label-small text-n-slate-12"
      >
        <input v-model="filters.callback" type="checkbox" class="!m-0" />
        {{ $t('BULK_MESSAGE.FILTERS.CALLBACK') }}
      </label>

      <textarea
        v-model="content"
        rows="4"
        maxlength="4096"
        class="!mb-0"
        :placeholder="$t('BULK_MESSAGE.PLACEHOLDER')"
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
          @click="addVariable(variable)"
        >
          {{ variableLabel(variable) }}
        </button>
      </div>

      <p
        class="mb-0 px-3 py-2 rounded-lg bg-n-alpha-1 text-label-small text-n-slate-12"
      >
        <template v-if="isLoadingPreview || !preview">
          {{ $t('BULK_MESSAGE.COUNTING') }}
        </template>
        <template v-else>
          {{ $t('BULK_MESSAGE.PREVIEW', { count: preview.reachable }) }}
          <span v-if="preview.outside_window" class="text-n-amber-11">
            {{
              $t('BULK_MESSAGE.OUTSIDE_WINDOW', {
                count: preview.outside_window,
              })
            }}
          </span>
          <span v-if="preview.total >= preview.limit" class="text-n-amber-11">
            {{ $t('BULK_MESSAGE.LIMIT', { limit: preview.limit }) }}
          </span>
        </template>
      </p>
    </div>
  </Dialog>
</template>
