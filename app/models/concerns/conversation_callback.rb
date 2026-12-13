# An agent flags a conversation when the customer is owed a return (a quote, a visit date,
# an answer from another department), with a note on what to return about. The flag stays
# until someone marks the return as done, so it survives transfers and closing.
module ConversationCallback
  extend ActiveSupport::Concern

  CALLBACK_KEY = 'callback'.freeze
  NOTE_MAX_LENGTH = 200

  def callback_pending?
    additional_attributes.is_a?(Hash) && additional_attributes.key?(CALLBACK_KEY)
  end

  # From an appointment (Agendamentos) the flag also carries its time and id
  def flag_callback!(note:, user:, due_at: nil, appointment_id: nil)
    callback = { 'note' => note, 'at' => Time.current.to_i, 'by_id' => user.id, 'by_name' => user.available_name,
                 'due_at' => due_at&.to_i, 'appointment_id' => appointment_id }.compact
    update!(additional_attributes: additional_attributes.to_h.merge(CALLBACK_KEY => callback))
  end

  def clear_callback!
    return unless callback_pending?

    update!(additional_attributes: additional_attributes.except(CALLBACK_KEY))
  end
end
