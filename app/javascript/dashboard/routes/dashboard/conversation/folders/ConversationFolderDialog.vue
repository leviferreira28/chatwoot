<script setup>
import { computed, ref } from 'vue';
import { useMapGetter } from 'dashboard/composables/store';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import {
  FOLDER_COLORS,
  folderColorClass,
} from 'dashboard/helper/conversationFolders';

// Creates or edits one of "Minhas pastas": name, color and who else sees it (agents, teams)
const props = defineProps({
  isSaving: { type: Boolean, default: false },
  currentUserId: { type: Number, required: true },
});

const emit = defineEmits(['save']);

const NAME_MAX_LENGTH = 40;

const dialogRef = ref(null);
const folderId = ref(null);
const name = ref('');
const color = ref('blue');
const sharedUserIds = ref([]);
const sharedTeamIds = ref([]);

const agents = useMapGetter('agents/getAgents');
const teams = useMapGetter('teams/getTeams');
const otherAgents = computed(() =>
  agents.value.filter(agent => agent.id !== props.currentUserId)
);

const toggle = (list, id) =>
  list.includes(id) ? list.filter(item => item !== id) : [...list, id];

const open = (folder = null) => {
  folderId.value = folder?.id || null;
  name.value = folder?.name || '';
  color.value = folder?.color || 'blue';
  sharedUserIds.value = [...(folder?.shared_user_ids || [])];
  sharedTeamIds.value = [...(folder?.shared_team_ids || [])];
  dialogRef.value.open();
};

const close = () => dialogRef.value.close();

const save = () => {
  if (!name.value.trim()) return;
  emit('save', {
    id: folderId.value,
    name: name.value.trim(),
    color: color.value,
    shared_user_ids: sharedUserIds.value,
    shared_team_ids: sharedTeamIds.value,
  });
};

defineExpose({ open, close });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="folderId ? $t('KZ_FOLDERS.EDIT') : $t('KZ_FOLDERS.NEW')"
    :confirm-button-label="$t('KZ_FOLDERS.SAVE')"
    :disable-confirm-button="!name.trim()"
    :is-loading="isSaving"
    @confirm="save"
  >
    <div class="flex flex-col gap-4">
      <label class="flex flex-col gap-1 text-label-small text-n-slate-11">
        {{ $t('KZ_FOLDERS.NAME') }}
        <input
          v-model="name"
          type="text"
          class="!mb-0"
          :maxlength="NAME_MAX_LENGTH"
          :placeholder="$t('KZ_FOLDERS.NAME_PLACEHOLDER')"
        />
      </label>

      <div class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('KZ_FOLDERS.COLOR') }}
        </span>
        <div class="flex flex-wrap gap-2">
          <button
            v-for="option in FOLDER_COLORS"
            :key="option"
            type="button"
            class="size-6 rounded-full outline outline-2 outline-offset-2"
            :class="[
              folderColorClass(option),
              color === option ? 'outline-n-slate-12' : 'outline-transparent',
            ]"
            :aria-label="option"
            @click="color = option"
          />
        </div>
      </div>

      <div class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('KZ_FOLDERS.SHARE_TEAMS') }}
        </span>
        <div class="flex flex-wrap gap-1.5">
          <button
            v-for="team in teams"
            :key="team.id"
            type="button"
            class="px-2 py-1 rounded-lg text-label-small outline outline-1 -outline-offset-1"
            :class="
              sharedTeamIds.includes(team.id)
                ? 'bg-n-blue-2 text-n-blue-11 outline-n-blue-6'
                : 'text-n-slate-11 outline-n-weak'
            "
            @click="sharedTeamIds = toggle(sharedTeamIds, team.id)"
          >
            {{ team.name }}
          </button>
        </div>
      </div>

      <div class="flex flex-col gap-1">
        <span class="text-label-small text-n-slate-11">
          {{ $t('KZ_FOLDERS.SHARE_AGENTS') }}
        </span>
        <div class="flex flex-wrap gap-1.5 max-h-40 overflow-y-auto">
          <button
            v-for="agent in otherAgents"
            :key="agent.id"
            type="button"
            class="px-2 py-1 rounded-lg text-label-small outline outline-1 -outline-offset-1"
            :class="
              sharedUserIds.includes(agent.id)
                ? 'bg-n-blue-2 text-n-blue-11 outline-n-blue-6'
                : 'text-n-slate-11 outline-n-weak'
            "
            @click="sharedUserIds = toggle(sharedUserIds, agent.id)"
          >
            {{ agent.available_name || agent.name }}
          </button>
        </div>
        <p class="mb-0 text-label-small text-n-slate-10">
          {{ $t('KZ_FOLDERS.SHARE_NOTE') }}
        </p>
      </div>
    </div>
  </Dialog>
</template>
