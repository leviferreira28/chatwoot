<script setup>
import { computed, ref } from 'vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import Input from 'dashboard/components-next/input/Input.vue';
import Avatar from 'dashboard/components-next/avatar/Avatar.vue';

const props = defineProps({
  agents: {
    type: Array,
    required: true,
  },
  currentUserId: {
    type: Number,
    required: true,
  },
});

const emit = defineEmits(['createDirect', 'createGroup']);

const MODES = { DIRECT: 'direct', GROUP: 'group' };

const dialogRef = ref(null);
const mode = ref(MODES.DIRECT);
const groupName = ref('');
const selectedIds = ref([]);

const otherAgents = computed(() =>
  props.agents.filter(agent => agent.id !== props.currentUserId)
);
const isGroup = computed(() => mode.value === MODES.GROUP);
const canCreate = computed(
  () => isGroup.value && groupName.value.trim() && selectedIds.value.length
);

const open = newMode => {
  mode.value = newMode;
  groupName.value = '';
  selectedIds.value = [];
  dialogRef.value.open();
};

const close = () => dialogRef.value.close();

const pickAgent = agent => {
  if (!isGroup.value) {
    emit('createDirect', agent.id);
    return;
  }
  selectedIds.value = selectedIds.value.includes(agent.id)
    ? selectedIds.value.filter(id => id !== agent.id)
    : [...selectedIds.value, agent.id];
};

const confirm = () => {
  if (!canCreate.value) return;
  emit('createGroup', {
    name: groupName.value.trim(),
    userIds: selectedIds.value,
  });
};

defineExpose({ open, close });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="
      isGroup ? $t('INTERNAL_CHAT.NEW_GROUP') : $t('INTERNAL_CHAT.NEW_DIRECT')
    "
    :description="isGroup ? '' : $t('INTERNAL_CHAT.PICK_AGENT')"
    :show-confirm-button="isGroup"
    :confirm-button-label="$t('INTERNAL_CHAT.CREATE')"
    :disable-confirm-button="!canCreate"
    @confirm="confirm"
  >
    <div class="flex flex-col gap-3">
      <Input
        v-if="isGroup"
        v-model="groupName"
        :label="$t('INTERNAL_CHAT.GROUP_NAME')"
      />
      <span v-if="isGroup" class="text-label-small text-n-slate-11">
        {{ $t('INTERNAL_CHAT.GROUP_MEMBERS') }}
      </span>
      <ul class="flex flex-col gap-1 max-h-72 overflow-y-auto">
        <li v-for="agent in otherAgents" :key="agent.id">
          <button
            type="button"
            class="flex items-center gap-2 w-full px-2 py-1.5 rounded-lg text-start hover:bg-n-alpha-1"
            :class="{ 'bg-n-alpha-2': selectedIds.includes(agent.id) }"
            @click="pickAgent(agent)"
          >
            <Avatar
              :name="agent.name"
              :src="agent.thumbnail"
              :status="agent.availability_status"
              :size="28"
              rounded-full
            />
            <span class="flex-1 text-body-main text-n-slate-12">
              {{ agent.name }}
            </span>
            <span
              v-if="selectedIds.includes(agent.id)"
              class="i-lucide-check size-4 text-n-brand"
            />
          </button>
        </li>
      </ul>
    </div>
  </Dialog>
</template>
