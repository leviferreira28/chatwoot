<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter, useStore } from 'dashboard/composables/store';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// Shortcut to bring colleagues into the conversation as participants: they follow it
// and can help without taking it over
const props = defineProps({
  conversation: { type: Object, required: true },
});

const { t } = useI18n();
const store = useStore();
const agents = useMapGetter('agents/getAgents');
const currentUserId = useMapGetter('getCurrentUserID');

const dialogRef = ref(null);
const search = ref('');
const selectedIds = ref([]);
const participantIds = ref([]);
const isSaving = ref(false);

const assigneeId = computed(() => props.conversation.meta?.assignee?.id);
const candidates = computed(() => {
  const term = search.value.trim().toLowerCase();
  return agents.value.filter(
    agent =>
      agent.id !== currentUserId.value &&
      agent.id !== assigneeId.value &&
      (!term || agent.name.toLowerCase().includes(term))
  );
});

const toggle = agentId => {
  selectedIds.value = selectedIds.value.includes(agentId)
    ? selectedIds.value.filter(id => id !== agentId)
    : [...selectedIds.value, agentId];
};

const openDialog = async () => {
  search.value = '';
  dialogRef.value.open();
  store.dispatch('agents/get');
  await store.dispatch('conversationWatchers/show', {
    conversationId: props.conversation.id,
  });
  const participants =
    store.getters['conversationWatchers/getByConversationId'](
      props.conversation.id
    ) || [];
  participantIds.value = participants.map(participant => participant.id);
  selectedIds.value = [...participantIds.value];
};

const save = async () => {
  isSaving.value = true;
  try {
    await store.dispatch('conversationWatchers/update', {
      conversationId: props.conversation.id,
      userIds: selectedIds.value,
    });
    useAlert(t('ADD_COLLEAGUE.DONE'));
    dialogRef.value.close();
  } catch (error) {
    useAlert(t('ADD_COLLEAGUE.ERROR'));
  } finally {
    isSaving.value = false;
  }
};
</script>

<template>
  <div class="flex items-center">
    <Button
      v-tooltip.top="$t('ADD_COLLEAGUE.BUTTON')"
      icon="i-lucide-user-plus"
      slate
      faded
      sm
      @click="openDialog"
    />
    <Dialog
      ref="dialogRef"
      :title="$t('ADD_COLLEAGUE.TITLE')"
      :description="$t('ADD_COLLEAGUE.DESCRIPTION')"
      :confirm-button-label="$t('ADD_COLLEAGUE.CONFIRM')"
      :is-loading="isSaving"
      width="md"
      @confirm="save"
    >
      <div class="flex flex-col gap-2">
        <input
          v-model="search"
          type="search"
          class="!mb-0"
          :placeholder="$t('ADD_COLLEAGUE.SEARCH')"
        />
        <ul class="flex flex-col m-0 p-0 list-none max-h-72 overflow-y-auto">
          <li v-for="agent in candidates" :key="agent.id">
            <button
              type="button"
              class="flex items-center justify-between w-full px-3 py-2 rounded-lg text-start text-body-main"
              :class="
                selectedIds.includes(agent.id)
                  ? 'bg-n-blue-2 text-n-blue-11'
                  : 'text-n-slate-12 hover:bg-n-alpha-1'
              "
              @click="toggle(agent.id)"
            >
              <span class="truncate">{{ agent.name }}</span>
              <span
                class="size-4 flex-shrink-0"
                :class="
                  selectedIds.includes(agent.id)
                    ? 'i-lucide-circle-check'
                    : 'i-lucide-circle-plus'
                "
              />
            </button>
          </li>
        </ul>
      </div>
    </Dialog>
  </div>
</template>
