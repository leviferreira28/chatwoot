# A pending return scheduled for a time (Agendamentos) is done once an agent writes to the
# customer at or after that time: the agent's reply is the return. Earlier replies, private
# notes and the bot's messages leave it pending.
module MessageAppointmentReturn
  extend ActiveSupport::Concern

  included do
    after_create_commit :complete_due_return, if: -> { outgoing? && !private? && sender.is_a?(User) }
  end

  private

  def complete_due_return
    callback = conversation.additional_attributes.to_h[ConversationCallback::CALLBACK_KEY]
    return if callback.blank? || callback['appointment_id'].blank? || callback['due_at'].blank?
    return if created_at < Time.zone.at(callback['due_at'])

    conversation.account.appointments.pending.find_by(id: callback['appointment_id'])&.finish!
  end
end
