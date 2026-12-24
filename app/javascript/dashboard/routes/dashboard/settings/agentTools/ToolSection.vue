<script setup>
import { computed, ref } from 'vue';
import Button from 'dashboard/components-next/button/Button.vue';
import Switch from 'dashboard/components-next/switch/Switch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';
import ToolRulesForm from './ToolRulesForm.vue';

// One section of an integration (Identificação, Financeiro...): a header that folds it and
// counts the tools on, compact tool cards that open to show their rules and a "Testar"
// button, and the rules that affect these tools. For gerar_contrato: who signs the contracts
// the AI generates (ZapSign or KzSign, when both work) and a link to where that signer's
// models are set.
const props = defineProps({
  section: { type: Object, required: true },
  config: { type: Object, required: true },
  limits: { type: Object, required: true },
  isSaving: { type: Boolean, default: false },
  googleMapsKeySaved: { type: Boolean, default: false },
  contractSigners: { type: Array, default: () => [] },
});

const emit = defineEmits(['toggle', 'save', 'test']);

const SIGNER_ROUTES = {
  zapsign: 'settings_integration_zapsign',
  kzsign: 'settings_integration_kz_signature',
};

const isOpen = ref(true);
const openTool = ref('');

const enabledCount = computed(
  () => props.section.tools.filter(tool => tool.enabled).length
);
const CONTRACTS_EXTRA = 'contratos';

const ruleExtras = computed(() =>
  props.section.extras.filter(extra => extra !== CONTRACTS_EXTRA)
);
const hasRules = computed(
  () => props.section.numbers.length > 0 || ruleExtras.value.length > 0
);
const hasContracts = computed(() =>
  props.section.extras.includes(CONTRACTS_EXTRA)
);
// The signer chosen, or the only one working (as the server picks it)
const contractSigner = computed(() =>
  props.contractSigners.includes(props.config.assinador)
    ? props.config.assinador
    : props.contractSigners[0]
);

const toggleTool = name => {
  openTool.value = openTool.value === name ? '' : name;
};
</script>

<template>
  <section class="rounded-xl outline outline-1 outline-n-weak bg-n-solid-1">
    <button
      type="button"
      class="flex items-center w-full gap-2 px-4 py-3 text-start"
      @click="isOpen = !isOpen"
    >
      <span
        class="size-4 text-n-slate-11"
        :class="isOpen ? 'i-lucide-chevron-down' : 'i-lucide-chevron-right'"
      />
      <span class="flex-1 text-heading-3 text-n-slate-12">
        {{ $t(`AGENT_TOOLS.SECTIONS.${section.key}`) }}
      </span>
      <span class="text-label-small text-n-slate-11">
        {{
          $t('AGENT_TOOLS.ENABLED_COUNT', {
            on: enabledCount,
            total: section.tools.length,
          })
        }}
      </span>
    </button>

    <div v-if="isOpen" class="flex flex-col gap-2 px-4 pb-4">
      <div
        v-for="tool in section.tools"
        :key="tool.name"
        class="flex flex-col gap-2 p-3 rounded-lg bg-n-alpha-1"
      >
        <div class="flex items-center gap-3">
          <button
            type="button"
            class="flex flex-col flex-1 min-w-0 gap-0.5 text-start"
            @click="toggleTool(tool.name)"
          >
            <span class="flex flex-wrap items-center gap-2">
              <code class="text-label text-n-slate-12">{{ tool.name }}</code>
              <span
                class="px-1.5 py-0.5 rounded-md text-label-small"
                :class="
                  tool.changes_data
                    ? 'bg-n-amber-3 text-n-amber-11'
                    : 'bg-n-alpha-2 text-n-slate-11'
                "
              >
                {{
                  tool.changes_data
                    ? $t('AGENT_TOOLS.CHANGES_DATA')
                    : $t('AGENT_TOOLS.READ_ONLY')
                }}
              </span>
              <span
                v-if="!tool.available"
                class="text-label-small text-n-ruby-11"
              >
                {{ $t('AGENT_TOOLS.NOT_CONFIGURED') }}
              </span>
            </span>
            <span
              class="text-label-small text-n-slate-11"
              :class="{ truncate: openTool !== tool.name }"
            >
              {{ tool.description }}
            </span>
          </button>
          <Switch
            :model-value="tool.enabled"
            :disabled="isSaving"
            @update:model-value="emit('toggle', tool, $event)"
          />
        </div>
        <div
          v-if="openTool === tool.name"
          class="flex flex-wrap items-end justify-between gap-2"
        >
          <span class="flex-1 text-label-small text-n-slate-11">
            <strong>{{ $t('AGENT_TOOLS.RULES') }}:</strong>
            {{ tool.rules }}
          </span>
          <Button
            :label="$t('AGENT_TOOLS.TEST_TOOL')"
            icon="i-lucide-flask-conical"
            slate
            faded
            xs
            @click="emit('test', tool.name)"
          />
        </div>
      </div>

      <div
        v-if="hasContracts"
        class="flex flex-col gap-2 pt-3 mt-1 border-t border-n-weak text-label-small text-n-slate-11"
      >
        <p v-if="!contractSigners.length" class="mb-0 text-n-amber-11">
          {{ $t('AGENT_TOOLS.CONTRACTS.NO_SIGNER') }}
        </p>
        <template v-else>
          <span class="flex items-center gap-1 font-medium text-n-slate-12">
            {{ $t('AGENT_TOOLS.CONTRACTS.SIGNER') }}
            <HelpTip
              :title="$t('AGENT_TOOLS.CONTRACTS.SIGNER')"
              :text="$t('AGENT_TOOLS.CONTRACTS.SIGNER_HELP')"
            />
          </span>
          <div class="flex flex-wrap gap-2">
            <Button
              v-for="signer in contractSigners"
              :key="signer"
              type="button"
              :label="$t(`AGENT_TOOLS.CONTRACTS.SIGNERS.${signer}`)"
              :slate="contractSigner !== signer"
              :faded="contractSigner !== signer"
              :disabled="isSaving || contractSigners.length === 1"
              sm
              @click="emit('save', { assinador: signer })"
            />
          </div>
          <p class="mb-0">
            <!-- eslint-disable-next-line @intlify/vue-i18n/no-dynamic-keys -->
            {{
              $t(`AGENT_TOOLS.CONTRACTS.WHERE_${contractSigner.toUpperCase()}`)
            }}
            <router-link
              :to="{ name: SIGNER_ROUTES[contractSigner] }"
              class="text-n-brand underline"
            >
              {{ $t('AGENT_TOOLS.CONTRACTS.OPEN') }}
            </router-link>
          </p>
        </template>
      </div>

      <div v-if="hasRules" class="pt-3 mt-1 border-t border-n-weak">
        <ToolRulesForm
          :numbers="section.numbers"
          :extras="ruleExtras"
          :title="$t('AGENT_TOOLS.SECTION_RULES')"
          :config="config"
          :limits="limits"
          :is-saving="isSaving"
          :google-maps-key-saved="googleMapsKeySaved"
          @save="(values, key) => emit('save', values, key)"
        />
      </div>
    </div>
  </section>
</template>
