# Marks the conversation's pending return as done. The return is flagged by an appointment
# (Agendamentos); finishing the return finishes that appointment too. Recorded in the
# conversation.
class Api::V1::Accounts::Conversations::CallbacksController < Api::V1::Accounts::Conversations::BaseController
  def destroy
    if @conversation.callback_pending?
      finish_return
      record_activity(I18n.t('conversations.callback.cleared', agent: Current.user.available_name))
    end
    head :ok
  end

  private

  def finish_return
    appointment_id = @conversation.additional_attributes.dig(ConversationCallback::CALLBACK_KEY, 'appointment_id')
    appointment = Current.account.appointments.pending.find_by(id: appointment_id) if appointment_id
    appointment ? appointment.finish! : @conversation.clear_callback!
  end

  def record_activity(content)
    @conversation.messages.create!(account_id: @conversation.account_id, inbox_id: @conversation.inbox_id, message_type: :activity, content: content)
  end
end
