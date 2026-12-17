<script setup>
import { ref, computed, reactive, onMounted } from 'vue';
import DOMPurify from 'dompurify';
import { useVuelidate } from '@vuelidate/core';
import { required, minLength, email } from '@vuelidate/validators';
import { useStore } from 'vuex';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useAlert } from 'dashboard/composables';
import VueHcaptcha from '@hcaptcha/vue3-hcaptcha';
import FormInput from '../../../../../components/Form/Input.vue';
import NextButton from 'dashboard/components-next/button/Button.vue';
import PasswordRequirements from './PasswordRequirements.vue';
import { isValidPassword } from 'shared/helpers/Validators';
import GoogleOAuthButton from '../../../../../components/GoogleOauth/Button.vue';
import { register } from '../../../../../api/auth';
import { getPublicPlans } from '../../../../../api/kzPlans';
import {
  formatPlanPrice,
  maskDocument,
  maskPhone,
} from 'dashboard/helper/kzPlans';

const props = defineProps({
  shopifyPendingInstall: {
    type: String,
    default: '',
  },
  planId: {
    type: Number,
    default: null,
  },
});

const MIN_PASSWORD_LENGTH = 6;

const store = useStore();
const { t } = useI18n();
const router = useRouter();

const hCaptcha = ref(null);
const isPasswordFocused = ref(false);
const isSignupInProgress = ref(false);

// KzNet sign-up: who signs up, the company (the account), CPF/CNPJ, mobile and the plan
const credentials = reactive({
  fullName: '',
  company: '',
  document: '',
  phone: '',
  planId: props.planId,
  email: '',
  password: '',
  hCaptchaClientResponse: '',
});

const plans = ref([]);
// With plans listed in Super Admin › Planos the sign-up asks for the company and plan
const isKzSignup = computed(
  () => !props.shopifyPendingInstall && plans.value.length > 0
);
const planLabel = plan =>
  `${plan.name} — ${formatPlanPrice(plan.price_cents)}${t('KZ_SIGNUP.PER_MONTH')}`;

onMounted(async () => {
  if (props.shopifyPendingInstall) return;
  const data = await getPublicPlans();
  plans.value = data.plans;
  if (!credentials.planId && plans.value.length === 1) {
    credentials.planId = plans.value[0].id;
  }
});

const documentDigits = computed(() => credentials.document.replace(/\D/g, ''));
const phoneDigits = computed(() => credentials.phone.replace(/\D/g, ''));

const rules = {
  credentials: {
    email: {
      required,
      email,
    },
    fullName: {
      required: value => !isKzSignup.value || !!value.trim(),
    },
    company: {
      required: value => !isKzSignup.value || !!value.trim(),
    },
    document: {
      validLength: () =>
        !isKzSignup.value || [11, 14].includes(documentDigits.value.length),
    },
    phone: {
      validLength: () =>
        !isKzSignup.value || [10, 11].includes(phoneDigits.value.length),
    },
    planId: {
      required: value => !isKzSignup.value || !!value,
    },
    password: {
      required,
      isValidPassword,
      minLength: minLength(MIN_PASSWORD_LENGTH),
    },
  },
};

const v$ = useVuelidate(rules, { credentials });

const globalConfig = computed(() => store.getters['globalConfig/get']);

const termsLink = computed(() =>
  t('REGISTER.TERMS_ACCEPT')
    .replace('https://www.chatwoot.com/terms', globalConfig.value.termsURL)
    .replace(
      'https://www.chatwoot.com/privacy-policy',
      globalConfig.value.privacyURL
    )
);

const sanitizedTermsLink = computed(() => DOMPurify.sanitize(termsLink.value));

const allowedLoginMethods = computed(
  () => window.chatwootConfig.allowedLoginMethods || ['email']
);

const showGoogleOAuth = computed(
  () =>
    !props.shopifyPendingInstall &&
    allowedLoginMethods.value.includes('google_oauth') &&
    Boolean(window.chatwootConfig.googleOAuthClientId)
);

const isFormValid = computed(() => !v$.value.$invalid);

const performRegistration = async () => {
  isSignupInProgress.value = true;
  try {
    await register({
      ...credentials,
      document: documentDigits.value,
      phone: phoneDigits.value,
      shopifyPendingInstallToken: props.shopifyPendingInstall,
    });
    router.push({
      name: 'auth_verify_email',
      state: { email: credentials.email },
    });
  } catch (error) {
    const errorMessage = error?.message || t('REGISTER.API.ERROR_MESSAGE');
    if (globalConfig.value.hCaptchaSiteKey) {
      hCaptcha.value.reset();
      credentials.hCaptchaClientResponse = '';
    }
    useAlert(errorMessage);
  } finally {
    isSignupInProgress.value = false;
  }
};

const submit = () => {
  if (isSignupInProgress.value) return;
  v$.value.$touch();
  if (v$.value.$invalid) return;
  isSignupInProgress.value = true;
  if (globalConfig.value.hCaptchaSiteKey) {
    hCaptcha.value.execute();
  } else {
    performRegistration();
  }
};

const onRecaptchaVerified = token => {
  credentials.hCaptchaClientResponse = token;
  performRegistration();
};

const onCaptchaError = () => {
  isSignupInProgress.value = false;
  credentials.hCaptchaClientResponse = '';
  hCaptcha.value.reset();
};
</script>

<template>
  <div class="flex-1">
    <form class="space-y-3" @submit.prevent="submit">
      <template v-if="isKzSignup">
        <FormInput
          v-model="credentials.fullName"
          name="full_name"
          :label="$t('KZ_SIGNUP.FULL_NAME')"
          :placeholder="$t('KZ_SIGNUP.FULL_NAME_PLACEHOLDER')"
          :has-error="v$.credentials.fullName.$error"
          :error-message="$t('KZ_SIGNUP.REQUIRED')"
          @blur="v$.credentials.fullName.$touch"
        />
        <FormInput
          v-model="credentials.company"
          name="company"
          :label="$t('KZ_SIGNUP.COMPANY')"
          :placeholder="$t('KZ_SIGNUP.COMPANY_PLACEHOLDER')"
          :has-error="v$.credentials.company.$error"
          :error-message="$t('KZ_SIGNUP.REQUIRED')"
          @blur="v$.credentials.company.$touch"
        />
        <FormInput
          :model-value="credentials.document"
          name="document"
          inputmode="numeric"
          :label="$t('KZ_SIGNUP.DOCUMENT')"
          :placeholder="$t('KZ_SIGNUP.DOCUMENT_PLACEHOLDER')"
          :has-error="v$.credentials.document.$error"
          :error-message="$t('KZ_SIGNUP.DOCUMENT_ERROR')"
          @update:model-value="credentials.document = maskDocument($event)"
          @blur="v$.credentials.document.$touch"
        />
        <FormInput
          :model-value="credentials.phone"
          name="phone"
          type="tel"
          :label="$t('KZ_SIGNUP.PHONE')"
          :placeholder="$t('KZ_SIGNUP.PHONE_PLACEHOLDER')"
          :has-error="v$.credentials.phone.$error"
          :error-message="$t('KZ_SIGNUP.PHONE_ERROR')"
          @update:model-value="credentials.phone = maskPhone($event)"
          @blur="v$.credentials.phone.$touch"
        />
        <label class="flex flex-col gap-1 text-sm font-medium text-n-slate-12">
          {{ $t('KZ_SIGNUP.PLAN') }}
          <select v-model="credentials.planId" class="!mb-0" name="plan">
            <option :value="null" disabled>
              {{ $t('KZ_SIGNUP.PLAN_PLACEHOLDER') }}
            </option>
            <option v-for="plan in plans" :key="plan.id" :value="plan.id">
              {{ planLabel(plan) }}
            </option>
          </select>
        </label>
      </template>
      <FormInput
        v-model="credentials.email"
        type="email"
        name="email_address"
        :class="{ error: v$.credentials.email.$error }"
        :label="$t('REGISTER.EMAIL.LABEL')"
        :placeholder="$t('REGISTER.EMAIL.PLACEHOLDER')"
        :has-error="v$.credentials.email.$error"
        :error-message="$t('REGISTER.EMAIL.ERROR')"
        @blur="v$.credentials.email.$touch"
      />
      <div class="relative">
        <FormInput
          v-model="credentials.password"
          type="password"
          name="password"
          :class="{ error: v$.credentials.password.$error }"
          :label="$t('LOGIN.PASSWORD.LABEL')"
          :placeholder="$t('SET_NEW_PASSWORD.PASSWORD.PLACEHOLDER')"
          :has-error="v$.credentials.password.$error"
          @focus="isPasswordFocused = true"
          @blur="
            isPasswordFocused = false;
            v$.credentials.password.$touch();
          "
        />
        <Transition
          enter-active-class="transition duration-200 ease-out origin-left"
          enter-from-class="opacity-0 scale-90 translate-x-1"
          enter-to-class="opacity-100 scale-100 translate-x-0"
          leave-active-class="transition duration-150 ease-in origin-left"
          leave-from-class="opacity-100 scale-100 translate-x-0"
          leave-to-class="opacity-0 scale-90 translate-x-1"
        >
          <PasswordRequirements
            v-if="isPasswordFocused"
            :password="credentials.password"
          />
        </Transition>
      </div>
      <VueHcaptcha
        v-if="globalConfig.hCaptchaSiteKey"
        ref="hCaptcha"
        size="invisible"
        :sitekey="globalConfig.hCaptchaSiteKey"
        @verify="onRecaptchaVerified"
        @error="onCaptchaError"
        @expired="onCaptchaError"
        @challenge-expired="onCaptchaError"
        @closed="onCaptchaError"
      />
      <NextButton
        lg
        type="submit"
        data-testid="submit_button"
        class="w-full font-medium"
        :label="$t('REGISTER.SUBMIT')"
        :disabled="isSignupInProgress || !isFormValid"
        :is-loading="isSignupInProgress"
      />
    </form>
    <GoogleOAuthButton v-if="showGoogleOAuth" class="mt-3">
      {{ $t('REGISTER.OAUTH.GOOGLE_SIGNUP') }}
    </GoogleOAuthButton>
    <p
      class="text-sm mt-5 mb-0 text-n-slate-11 [&>a]:text-n-blue-10 [&>a]:font-medium [&>a]:hover:text-n-blue-11"
      v-html="sanitizedTermsLink"
    />
  </div>
</template>
