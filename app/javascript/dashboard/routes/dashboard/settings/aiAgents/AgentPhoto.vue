<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import AiAgentsAPI from 'dashboard/api/aiAgents';
import Avatar from 'next/avatar/Avatar.vue';
import Button from 'dashboard/components-next/button/Button.vue';

// The agent's photo, shown on its messages in the conversation; saved right away (the rest
// of the form waits for "Salvar"). Without one, the initial of its name.
const props = defineProps({
  agent: { type: Object, required: true },
  name: { type: String, default: '' },
});

const { t } = useI18n();
const avatarUrl = ref('');
const isSaving = ref(false);
const fileInput = ref(null);

watch(
  () => props.agent.avatar_url,
  url => {
    avatarUrl.value = url || '';
  },
  { immediate: true }
);

const update = async request => {
  isSaving.value = true;
  try {
    const { data } = await request();
    avatarUrl.value = data.avatar_url || '';
  } catch (error) {
    useAlert(t('AI_AGENTS.PHOTO.ERROR'));
  } finally {
    isSaving.value = false;
  }
};

const upload = event => {
  const [file] = event.target.files;
  event.target.value = '';
  if (file) update(() => AiAgentsAPI.uploadAvatar(props.agent.id, file));
};

const remove = () => update(() => AiAgentsAPI.removeAvatar(props.agent.id));
</script>

<template>
  <div class="flex items-center gap-3">
    <Avatar :name="name || '?'" :src="avatarUrl" :size="40" rounded-full />
    <div class="flex flex-col gap-1">
      <span class="text-label-small text-n-slate-11">
        {{ $t('AI_AGENTS.PHOTO.TITLE') }}
      </span>
      <div v-if="agent.id" class="flex gap-2">
        <Button
          :label="$t('AI_AGENTS.PHOTO.CHOOSE')"
          icon="i-lucide-image-up"
          slate
          faded
          xs
          :is-loading="isSaving"
          @click="fileInput.click()"
        />
        <Button
          v-if="avatarUrl"
          :label="$t('AI_AGENTS.PHOTO.REMOVE')"
          ruby
          faded
          xs
          :disabled="isSaving"
          @click="remove"
        />
        <input
          ref="fileInput"
          type="file"
          accept="image/png,image/jpeg,image/webp,image/gif"
          class="hidden"
          @change="upload"
        />
      </div>
      <span v-else class="text-label-small text-n-slate-10">
        {{ $t('AI_AGENTS.PHOTO.AFTER_SAVE') }}
      </span>
    </div>
  </div>
</template>
