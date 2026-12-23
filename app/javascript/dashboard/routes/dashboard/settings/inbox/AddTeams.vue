<script setup>
import { computed, onMounted, ref } from 'vue';
import { useStore } from 'vuex';
import { useRoute, useRouter } from 'vue-router';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import InboxTeamsAPI from 'dashboard/api/inboxTeams';
import NextButton from 'dashboard/components-next/button/Button.vue';
import TagInput from 'dashboard/components-next/taginput/TagInput.vue';
import PageHeader from '../SettingsSubPageHeader.vue';
import InboxAiAgent from '../aiAgents/InboxAiAgent.vue';

// Last step of a new channel: the teams that attend it ("Times do canal"). Their members
// get the channel; nobody is added to it one by one.
const store = useStore();
const route = useRoute();
const router = useRouter();
const { t } = useI18n();

const teams = useMapGetter('teams/getTeams');
const selectedTeamIds = ref([]);
const isSaving = ref(false);
const aiAgentRef = ref(null);

const selectedTeamNames = computed(() =>
  selectedTeamIds.value.map(
    id => teams.value.find(team => team.id === id)?.name ?? ''
  )
);

const teamMenuItems = computed(() =>
  teams.value
    .filter(({ id }) => !selectedTeamIds.value.includes(id))
    .map(({ id, name }) => ({ label: name, value: id, action: 'select' }))
);

const addTeam = ({ value }) => {
  if (!selectedTeamIds.value.includes(value)) selectedTeamIds.value.push(value);
};

const removeTeam = index => {
  selectedTeamIds.value.splice(index, 1);
};

const finish = async () => {
  isSaving.value = true;
  const inboxId = route.params.inbox_id;
  try {
    await InboxTeamsAPI.update(inboxId, selectedTeamIds.value);
    // KzChat: the AI agent of the new channel, when one was chosen
    await aiAgentRef.value.save();
    store.dispatch('teams/get');
    store.dispatch('inboxes/get');
    router.replace({
      name: 'settings_inbox_finish',
      params: { page: 'new', inbox_id: inboxId },
    });
  } catch (error) {
    useAlert(error?.response?.data?.error || t('TEAM_CHANNELS.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

onMounted(() => store.dispatch('teams/get'));
</script>

<template>
  <div class="h-full w-full p-6 col-span-6">
    <form class="flex flex-col mx-0" @submit.prevent="finish">
      <PageHeader
        :header-title="$t('TEAM_CHANNELS.STEP_TITLE')"
        :header-content="$t('TEAM_CHANNELS.STEP_DESC')"
      />
      <div class="w-full mb-4">
        <label>
          {{ $t('TEAM_CHANNELS.TAB_LABEL') }}
          <div
            v-if="teams.length"
            data-testid="team-selector"
            class="rounded-xl outline outline-1 -outline-offset-1 outline-n-weak hover:outline-n-strong px-2 py-2"
          >
            <TagInput
              :model-value="selectedTeamNames"
              :placeholder="$t('TEAM_CHANNELS.PICK_TEAMS')"
              :menu-items="teamMenuItems"
              show-dropdown
              skip-label-dedup
              @add="addTeam"
              @remove="removeTeam"
            />
          </div>
        </label>
        <p v-if="!teams.length" class="mb-0 text-body-main text-n-slate-11">
          {{ $t('TEAM_CHANNELS.NO_TEAMS') }}
        </p>
      </div>
      <div class="w-full mb-4">
        <InboxAiAgent
          ref="aiAgentRef"
          :inbox-id="$route.params.inbox_id"
          :save-button="false"
        />
      </div>
      <div class="w-full">
        <NextButton
          type="submit"
          :is-loading="isSaving"
          solid
          blue
          :label="$t('TEAM_CHANNELS.FINISH')"
        />
      </div>
    </form>
  </div>
</template>
