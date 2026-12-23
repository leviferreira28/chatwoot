<script setup>
import { computed, ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRouter } from 'vue-router';
import { useStore } from 'vuex';
import { useAlert } from 'dashboard/composables';
import { useMapGetter } from 'dashboard/composables/store';
import { useAccount } from 'dashboard/composables/useAccount';
import { conversationUrl, frontendURL } from 'dashboard/helper/URLHelper';
import ConversationToolsAPI from 'dashboard/api/conversationTools';
import ContactAPI from 'dashboard/api/contacts';
import { useInternalChat } from 'dashboard/composables/useInternalChat';
import {
  CHANNEL_KINDS,
  START_STATUSES,
  formatBrazilianPhone,
  matchingCannedResponses,
  normalizeTypedPhone,
  startableInboxes,
  whatsappDigits,
} from 'dashboard/helper/quickStart';
import Button from 'dashboard/components-next/button/Button.vue';
import Dialog from 'dashboard/components-next/dialog/Dialog.vue';
import { useAdmin } from 'dashboard/composables/useAdmin';
import { teamsServingInbox } from 'dashboard/helper/teamChannels';

// Starts a conversation by number, in the shape of ZPRO's "Nova conversa": channel kind,
// session, queue, contact search or number, an optional first message and whether the
// conversation stays with the agent or waits in the queue. A Brazilian mobile typed with the
// ninth digit is corrected to the WhatsApp format (the agent can keep it). A number another
// agent is serving is not started: the dialog says who has it and offers the internal chat.
const CONTACT_SEARCH_DELAY_MS = 300;
const MIN_PHONE_DIGITS = 12;

const { t } = useI18n();
const router = useRouter();
const store = useStore();
const inboxes = useMapGetter('inboxes/getUsableInboxes');
const allTeams = useMapGetter('teams/getTeams');
const { isAdmin } = useAdmin();
const cannedResponses = useMapGetter('getCannedResponses');
const accountId = useMapGetter('getCurrentAccountId');
const { currentAccount } = useAccount();
const { startDirect, openRoom, isWindowOpen } = useInternalChat();

const dialogRef = ref(null);
const channelKind = ref('all');
const inboxId = ref(null);
const teamId = ref('');
// Agents start conversations only in their own teams; administrators in any. Either way,
// only teams that serve the chosen channel ("Canais do time")
const teams = computed(() =>
  teamsServingInbox(allTeams.value, inboxId.value).filter(
    team => isAdmin.value || team.is_member
  )
);
const contactQuery = ref('');
const contactResults = ref([]);
const phoneNumber = ref('');
const name = ref('');
const keepNumber = ref(false);
const message = ref('');
const status = ref('open');
const isSaving = ref(false);
const taken = ref(null);
let searchTimer = null;

const inboxOptions = computed(() =>
  startableInboxes(inboxes.value, channelKind.value)
);
const stripNinth = computed(
  () => currentAccount.value?.settings?.whatsapp_strip_ninth_digit === true
);
const typedDigits = computed(() => normalizeTypedPhone(phoneNumber.value));
const correctedDigits = computed(() =>
  whatsappDigits(typedDigits.value, stripNinth.value)
);
const hasCorrection = computed(
  () => correctedDigits.value !== typedDigits.value
);
const finalDigits = computed(() =>
  keepNumber.value ? typedDigits.value : correctedDigits.value
);
const cannedOptions = computed(() =>
  matchingCannedResponses(cannedResponses.value, message.value)
);
// The conversation goes to a team's queue: with one team it comes chosen, with two or more
// the agent picks one; only an account without teams starts without one
const needsTeam = computed(() => teams.value.length > 0);
const isReady = computed(
  () =>
    inboxId.value &&
    finalDigits.value.length >= MIN_PHONE_DIGITS &&
    (!needsTeam.value || Boolean(teamId.value))
);

watch(teams, options => {
  if (!options.some(team => team.id === teamId.value)) {
    teamId.value = options.length === 1 ? options[0].id : '';
  }
});
watch(phoneNumber, () => {
  taken.value = null;
  keepNumber.value = false;
});
watch(inboxOptions, options => {
  if (!options.some(inbox => inbox.id === inboxId.value)) {
    inboxId.value = options[0]?.id || null;
  }
});
watch(contactQuery, query => {
  clearTimeout(searchTimer);
  if (query.trim().length < 2) {
    contactResults.value = [];
    return;
  }
  searchTimer = setTimeout(async () => {
    try {
      const { data } = await ContactAPI.search(query.trim());
      contactResults.value = data.payload
        .filter(contact => contact.phone_number)
        .slice(0, 6);
    } catch (error) {
      contactResults.value = [];
    }
  }, CONTACT_SEARCH_DELAY_MS);
});

const pickContact = contact => {
  phoneNumber.value = contact.phone_number;
  name.value = contact.name;
  contactQuery.value = '';
  contactResults.value = [];
};

const pickCanned = response => {
  message.value = response.content;
};

// prefill: { phone, name } of a contact, from an appointment's "Iniciar conversa"
const open = (prefill = {}) => {
  channelKind.value = 'all';
  inboxId.value = inboxOptions.value[0]?.id || null;
  teamId.value = teams.value.length === 1 ? teams.value[0].id : '';
  contactQuery.value = '';
  contactResults.value = [];
  phoneNumber.value = prefill.phone || '';
  name.value = prefill.name || '';
  message.value = '';
  status.value = 'open';
  taken.value = null;
  store.dispatch('getCannedResponse');
  dialogRef.value.open();
};

const start = async () => {
  // Enter in the form also confirms; without a session there is nothing to start from
  if (!isReady.value || isSaving.value) return;
  isSaving.value = true;
  try {
    const { data } = await ConversationToolsAPI.quickStart({
      inboxId: inboxId.value,
      phoneNumber: `+${finalDigits.value}`,
      name: name.value.trim(),
      teamId: teamId.value || null,
      message: message.value.trim(),
      status: status.value,
      keepNumber: keepNumber.value,
    });
    dialogRef.value.close();
    router.push(
      frontendURL(conversationUrl({ accountId: accountId.value, id: data.id }))
    );
  } catch (error) {
    if (error?.response?.status === 409) {
      taken.value = error.response.data;
      return;
    }
    useAlert(
      error?.response?.data?.error || t('CONVERSATION_TOOLS.QUICK_START.ERROR')
    );
  } finally {
    isSaving.value = false;
  }
};

const talkToAgent = async () => {
  try {
    const room = await startDirect(taken.value.assignee.id);
    dialogRef.value.close();
    isWindowOpen.value = true;
    openRoom(room.id);
  } catch (error) {
    useAlert(t('INTERNAL_CHAT.CREATE_ERROR'));
  }
};

defineExpose({ open });
</script>

<template>
  <Dialog
    ref="dialogRef"
    :title="$t('CONVERSATION_TOOLS.QUICK_START.TITLE')"
    :description="$t('CONVERSATION_TOOLS.QUICK_START.DESCRIPTION')"
    :confirm-button-label="$t('CONVERSATION_TOOLS.QUICK_START.CONFIRM')"
    :disable-confirm-button="!isReady"
    :is-loading="isSaving"
    width="lg"
    @confirm="start"
  >
    <div class="flex flex-col gap-4">
      <div class="flex flex-col gap-2">
        <span class="text-label-small font-medium text-n-slate-12">
          {{ $t('CONVERSATION_TOOLS.QUICK_START.SESSION') }}
        </span>
        <div class="flex flex-wrap gap-2">
          <Button
            v-for="kind in CHANNEL_KINDS"
            :key="kind"
            :label="$t(`CONVERSATION_TOOLS.QUICK_START.KINDS.${kind}`)"
            :faded="channelKind !== kind"
            :slate="channelKind !== kind"
            sm
            @click="channelKind = kind"
          />
        </div>
        <select v-if="inboxOptions.length" v-model="inboxId" class="!mb-0">
          <option
            v-for="inbox in inboxOptions"
            :key="inbox.id"
            :value="inbox.id"
          >
            {{ inbox.name }}
          </option>
        </select>
        <p
          v-else
          class="mb-0 px-3 py-2 rounded-lg bg-n-alpha-1 text-label-small font-normal text-n-slate-11"
        >
          {{ $t('CONVERSATION_TOOLS.QUICK_START.NO_SESSION') }}
        </p>
      </div>

      <label
        class="flex flex-col gap-2 text-label-small font-medium text-n-slate-12"
      >
        {{ $t('CONVERSATION_TOOLS.QUICK_START.TEAM') }}
        <select v-model="teamId" class="!mb-0 font-normal">
          <option value="" :disabled="needsTeam">
            {{
              needsTeam
                ? $t('CONVERSATION_TOOLS.QUICK_START.TEAM_PICK')
                : $t('CONVERSATION_TOOLS.QUICK_START.TEAM_AUTOMATIC')
            }}
          </option>
          <option v-for="team in teams" :key="team.id" :value="team.id">
            {{ team.name }}
          </option>
        </select>
      </label>

      <div class="flex flex-col gap-2">
        <span class="text-label-small font-medium text-n-slate-12">
          {{ $t('CONVERSATION_TOOLS.QUICK_START.PHONE') }}
        </span>
        <div class="relative">
          <span
            class="absolute i-lucide-search size-4 text-n-slate-10 top-1/2 -translate-y-1/2 start-3"
          />
          <input
            v-model="contactQuery"
            type="search"
            class="!mb-0 !ps-9"
            :placeholder="$t('CONVERSATION_TOOLS.QUICK_START.SEARCH_CONTACT')"
          />
          <ul
            v-if="contactResults.length"
            class="absolute z-10 w-full mt-1 py-1 rounded-lg bg-n-solid-2 outline outline-1 outline-n-weak shadow-lg"
          >
            <li v-for="contact in contactResults" :key="contact.id">
              <button
                type="button"
                class="flex justify-between w-full gap-2 px-3 py-1.5 text-start text-label-small hover:bg-n-alpha-2"
                @click="pickContact(contact)"
              >
                <span class="truncate text-n-slate-12">{{ contact.name }}</span>
                <span class="shrink-0 text-n-slate-11">
                  {{ contact.phone_number }}
                </span>
              </button>
            </li>
          </ul>
        </div>
        <input
          v-model="phoneNumber"
          type="tel"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.QUICK_START.PHONE_PLACEHOLDER')"
        />
        <p class="mb-0 text-label-small text-n-slate-11">
          {{ $t('CONVERSATION_TOOLS.QUICK_START.PHONE_HINT') }}
        </p>
        <div
          v-if="hasCorrection"
          class="flex flex-col gap-2 p-3 rounded-lg bg-n-amber-9/10 text-n-amber-12"
        >
          <p class="mb-0 text-label-small">
            {{
              keepNumber
                ? $t('CONVERSATION_TOOLS.QUICK_START.NINTH_KEPT')
                : $t('CONVERSATION_TOOLS.QUICK_START.NINTH_FIXED', {
                    from: formatBrazilianPhone(typedDigits),
                    to: formatBrazilianPhone(correctedDigits),
                  })
            }}
          </p>
          <Button
            :label="
              keepNumber
                ? $t('CONVERSATION_TOOLS.QUICK_START.NINTH_APPLY')
                : $t('CONVERSATION_TOOLS.QUICK_START.NINTH_KEEP')
            "
            amber
            faded
            xs
            class="self-start"
            @click="keepNumber = !keepNumber"
          />
        </div>
        <input
          v-model="name"
          class="!mb-0"
          :placeholder="$t('CONVERSATION_TOOLS.QUICK_START.NAME')"
        />
      </div>

      <div class="relative flex flex-col gap-2">
        <span class="text-label-small font-medium text-n-slate-12">
          {{ $t('CONVERSATION_TOOLS.QUICK_START.MESSAGE') }}
        </span>
        <textarea
          v-model="message"
          rows="3"
          class="!mb-0 resize-y"
          :placeholder="
            $t('CONVERSATION_TOOLS.QUICK_START.MESSAGE_PLACEHOLDER')
          "
        />
        <ul
          v-if="cannedOptions.length"
          class="absolute z-10 w-full top-full mt-1 py-1 rounded-lg bg-n-solid-2 outline outline-1 outline-n-weak shadow-lg"
        >
          <li v-for="response in cannedOptions" :key="response.id">
            <button
              type="button"
              class="flex flex-col w-full px-3 py-1.5 text-start hover:bg-n-alpha-2"
              @click="pickCanned(response)"
            >
              <span class="text-label-small font-medium text-n-slate-12">
                {{
                  $t('CONVERSATION_TOOLS.QUICK_START.CANNED_CODE', {
                    code: response.short_code,
                  })
                }}
              </span>
              <span class="text-label-small text-n-slate-11 truncate">
                {{ response.content }}
              </span>
            </button>
          </li>
        </ul>
        <p
          class="flex items-center gap-1 mb-0 text-label-small text-n-slate-11"
        >
          <span class="i-lucide-message-square-quote size-3.5" />
          {{ $t('CONVERSATION_TOOLS.QUICK_START.CANNED_HINT') }}
        </p>
      </div>

      <div class="flex flex-col gap-2">
        <span class="text-label-small font-medium text-n-slate-12">
          {{ $t('CONVERSATION_TOOLS.QUICK_START.STATUS') }}
        </span>
        <div class="grid grid-cols-2 gap-2">
          <label
            v-for="option in START_STATUSES"
            :key="option"
            class="flex items-start gap-2 p-3 rounded-lg outline outline-1 -outline-offset-1 cursor-pointer"
            :class="
              status === option
                ? 'outline-n-brand bg-n-brand/5'
                : 'outline-n-weak'
            "
          >
            <input v-model="status" type="radio" :value="option" class="mt-1" />
            <span class="flex flex-col">
              <span class="text-body-main text-n-slate-12">
                {{
                  $t(`CONVERSATION_TOOLS.QUICK_START.STATUSES.${option}.TITLE`)
                }}
              </span>
              <span class="text-label-small text-n-slate-11">
                {{
                  $t(`CONVERSATION_TOOLS.QUICK_START.STATUSES.${option}.HINT`)
                }}
              </span>
            </span>
          </label>
        </div>
      </div>

      <p class="mb-0 text-label-small text-n-slate-11">
        {{ $t('CONVERSATION_TOOLS.QUICK_START.HINT') }}
      </p>
      <div
        v-if="taken"
        class="flex flex-col gap-2 p-3 rounded-lg bg-n-amber-9/10 text-n-amber-12"
      >
        <p class="flex items-start gap-2 mb-0 text-body-main">
          <span class="i-lucide-user-check size-4 mt-0.5 shrink-0" />
          {{ taken.error }}
        </p>
        <Button
          :label="
            $t('CONVERSATION_TOOLS.QUICK_START.TALK_TO_AGENT', {
              name: taken.assignee.name,
            })
          "
          icon="i-ph-chats-circle-duotone"
          amber
          faded
          sm
          class="self-start"
          @click="talkToAgent"
        />
      </div>
    </div>
  </Dialog>
</template>
