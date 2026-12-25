<script setup>
import { computed, ref } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import QualityAuditAPI from 'dashboard/api/qualityAudit';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import { CLASS_TEXT } from 'dashboard/helper/qualityAudit';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';

// One audited conversation: each criterion with its classification and justification, the
// critical failure, the AI's points and recommendation, and a link to the conversation
const CRITERION_TEXT = {
  CONFORME: 'text-n-teal-11',
  'PARCIALMENTE CONFORME': 'text-n-amber-11',
  'NAO CONFORME': 'text-n-ruby-11',
};

const { t } = useI18n();
const accountId = useMapGetter('getCurrentAccountId');

const dialogRef = ref(null);
const item = ref(null);

const result = computed(() => item.value?.result || {});
const conversationLink = computed(() =>
  item.value?.conversation_id
    ? frontendURL(
        conversationUrl({
          accountId: accountId.value,
          id: item.value.conversation_id,
        })
      )
    : null
);
const classificationLabel = value =>
  t(`QUALITY_AUDIT.CRITERION.${value.replace(/[ /]/g, '_')}`);

const open = async id => {
  item.value = null;
  dialogRef.value?.open();
  try {
    const { data } = await QualityAuditAPI.getItem(id);
    item.value = data;
  } catch (error) {
    useAlert(t('QUALITY_AUDIT.LOAD_ERROR'));
    dialogRef.value?.close();
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    width="3xl"
    overflow-y-auto
    :title="
      item
        ? $t('QUALITY_AUDIT.ITEM.TITLE', {
            id: item.conversation_id,
            agent: item.user.name,
          })
        : ''
    "
    :show-cancel-button="false"
    :show-confirm-button="false"
  >
    <div v-if="item" class="flex flex-col gap-4 text-body-main">
      <div class="flex flex-wrap items-center gap-3">
        <span
          class="text-heading-1 tabular-nums"
          :class="CLASS_TEXT[item.classification]"
        >
          {{ item.score ?? '—' }}
        </span>
        <span :class="CLASS_TEXT[item.classification]">
          {{ $t(`QUALITY_AUDIT.CLASSES.${item.classification || 'NONE'}`) }}
        </span>
        <span v-if="item.team.name" class="text-n-slate-11">
          · {{ item.team.name }}
        </span>
        <span v-if="item.audio_limited" class="text-n-amber-11">
          · {{ $t('QUALITY_AUDIT.ITEM.AUDIO_LIMITED') }}
        </span>
        <a
          v-if="conversationLink"
          :href="conversationLink"
          target="_blank"
          rel="noopener noreferrer"
          class="ms-auto text-n-blue-11 hover:underline"
        >
          {{ $t('QUALITY_AUDIT.ITEM.OPEN_CONVERSATION') }}
        </a>
      </div>

      <p
        v-if="item.error"
        class="px-3 py-2 rounded-lg bg-n-ruby-2 text-n-ruby-11"
      >
        {{ $t('QUALITY_AUDIT.ITEM.FAILED', { error: item.error }) }}
      </p>
      <p
        v-if="item.critical"
        class="px-3 py-2 rounded-lg bg-n-ruby-2 text-n-ruby-11"
      >
        <strong>{{ $t('QUALITY_AUDIT.ITEM.CRITICAL') }}</strong>
        {{ result.falha_critica_descricao }}
      </p>

      <table v-if="result.criterios" class="w-full text-start">
        <tbody>
          <tr
            v-for="criterion in result.criterios"
            :key="criterion.criterio"
            class="border-b border-n-weak align-top"
          >
            <td class="py-2 pe-3 font-medium text-n-slate-12 whitespace-nowrap">
              {{ criterion.criterio }}
            </td>
            <td
              class="py-2 pe-3 whitespace-nowrap"
              :class="
                CRITERION_TEXT[criterion.classificacao] || 'text-n-slate-10'
              "
            >
              {{ classificationLabel(criterion.classificacao) }}
            </td>
            <td class="py-2 text-n-slate-11">{{ criterion.justificativa }}</td>
          </tr>
        </tbody>
      </table>

      <div v-if="result.pontos_fortes?.length" class="flex flex-col gap-1">
        <strong class="text-n-teal-11">{{
          $t('QUALITY_AUDIT.ITEM.STRENGTHS')
        }}</strong>
        <ul class="ps-4 list-disc">
          <li v-for="point in result.pontos_fortes" :key="point">
            {{ point }}
          </li>
        </ul>
      </div>
      <div v-if="result.pontos_melhoria?.length" class="flex flex-col gap-1">
        <strong class="text-n-amber-11">{{
          $t('QUALITY_AUDIT.ITEM.IMPROVEMENTS')
        }}</strong>
        <ul class="ps-4 list-disc">
          <li v-for="point in result.pontos_melhoria" :key="point">
            {{ point }}
          </li>
        </ul>
      </div>
      <p v-if="result.recomendacao_acao">
        <strong>{{ $t('QUALITY_AUDIT.ITEM.RECOMMENDATION') }}</strong>
        {{ result.recomendacao_acao }}
      </p>
      <p v-if="result.observacoes_adicionais" class="text-n-slate-11">
        <strong>{{ $t('QUALITY_AUDIT.ITEM.NOTES') }}</strong>
        {{ result.observacoes_adicionais }}
      </p>
    </div>
  </Dialog>
</template>
