import { ref } from 'vue';
import ColleagueInvitationsAPI from 'dashboard/api/colleagueInvitations';

// "Convidar colega": the invitations this agent received and has not answered yet, shared by
// the corner alerts and the conversation, which stays covered until the agent accepts.
const invitations = ref([]);

export const useColleagueInvitations = () => {
  const remove = id => {
    invitations.value = invitations.value.filter(item => item.id !== id);
  };

  const add = invitation => {
    remove(invitation.id);
    invitations.value = [...invitations.value, invitation];
  };

  const loadMine = async () => {
    const { data } = await ColleagueInvitationsAPI.mine();
    invitations.value = data.payload;
  };

  const pendingFor = conversationDisplayId =>
    invitations.value.find(
      item => item.conversation_id === Number(conversationDisplayId)
    );

  return { invitations, remove, add, loadMine, pendingFor };
};
