<script setup>
import Switch from 'dashboard/components-next/switch/Switch.vue';
import HelpTip from 'dashboard/components-next/helpTip/HelpTip.vue';

// What the customer goes through to sign with KzSign, grouped: the confirmation codes, the
// location, the photos (document and selfie) and the ways to sign. Used on a contract model (Integração › KzSign) and when
// sending a contract (changes only that send). At least one code and one way to sign stay
// on: the last one of a group can't be turned off.
const props = defineProps({
  modelValue: { type: Object, required: true },
  disabled: { type: Boolean, default: false },
});
const emit = defineEmits(['update:modelValue']);

const GROUPS = [
  { key: 'CODES', options: ['whatsapp_code', 'email_code'], atLeastOne: true },
  { key: 'CHECKS', options: ['location'], atLeastOne: false },
  {
    key: 'PHOTOS',
    options: [
      'document_photo',
      'document_upload',
      'selfie',
      'ai_check',
      'ai_block',
    ],
    atLeastOne: false,
  },
  { key: 'SIGNATURE', options: ['draw', 'type'], atLeastOne: true },
];

// An option that only means something with another one on
const DEPENDS_ON = {
  document_upload: 'document_photo',
  ai_check: 'document_photo',
  ai_block: 'ai_check',
};

const isLastOn = (group, option) =>
  group.atLeastOne &&
  props.modelValue[option] &&
  group.options.filter(item => props.modelValue[item]).length === 1;

const toggle = (option, value) => {
  emit('update:modelValue', { ...props.modelValue, [option]: value });
};
</script>

<template>
  <div class="flex flex-col gap-3">
    <div v-for="group in GROUPS" :key="group.key" class="flex flex-col gap-2">
      <span class="flex items-center gap-1 text-label-small text-n-slate-11">
        {{ $t(`KZ_SIGNATURE.OPTIONS.${group.key}`) }}
        <HelpTip
          :title="$t(`KZ_SIGNATURE.OPTIONS.${group.key}`)"
          :text="$t(`KZ_SIGNATURE.OPTIONS.${group.key}_HELP`)"
        />
      </span>
      <label
        v-for="option in group.options"
        :key="option"
        class="flex items-center gap-2 text-label-small text-n-slate-12"
        :class="{ 'ps-6': DEPENDS_ON[option] }"
      >
        <Switch
          :model-value="modelValue[option]"
          :disabled="
            disabled ||
            isLastOn(group, option) ||
            (DEPENDS_ON[option] && !modelValue[DEPENDS_ON[option]])
          "
          @update:model-value="toggle(option, $event)"
        />
        {{ $t(`KZ_SIGNATURE.OPTIONS.${option.toUpperCase()}`) }}
      </label>
    </div>
  </div>
</template>
