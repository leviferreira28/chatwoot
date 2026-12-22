import { computed, toValue } from 'vue';
import { useI18n } from 'vue-i18n';
import { useMapGetter } from 'dashboard/composables/store';
import { useAccount } from 'dashboard/composables/useAccount';
import {
  greetingPeriod,
  renderStandardMessage,
} from 'dashboard/helper/standardMessages';
import { conversationProtocol } from 'dashboard/helper/conversationTimer';

// The account's standard greeting ("Mensagens padrão") filled in for one conversation and
// the current agent. Used by the "Enviar saudação" button and sent when the agent starts a
// conversation that came by distribution or transfer ("Iniciar atendimento").
export function useStandardGreeting(chat) {
  const { t } = useI18n();
  // The account record with its settings; the login's account list has no settings
  const { currentAccount } = useAccount();
  const currentUser = useMapGetter('getCurrentUser');

  const template = computed(
    () => currentAccount.value?.settings?.greeting_message || ''
  );

  // Taking from Espera or Automação leaves the greeting in the reply box (not sent)
  const onTake = computed(
    () => currentAccount.value?.settings?.greeting_on_take === true
  );

  const greetingText = () => {
    const conversation = toValue(chat);
    return renderStandardMessage(template.value, {
      greeting: t(
        `STANDARD_MESSAGES.GREETINGS.${greetingPeriod(new Date().getHours())}`
      ),
      contactName: conversation?.meta?.sender?.name,
      protocol: conversationProtocol(conversation),
      agentName: currentUser.value?.display_name || currentUser.value?.name,
    });
  };

  return { template, onTake, greetingText };
}
