# "Agendamentos": a return or future service an agent schedules for a contact, from the
# conversation, the contact or the Agendamentos page. At the time, the owner gets a warning
# with a shortcut to the conversation (Appointments::NotifyDueJob). From a conversation it
# also marks the conversation as owed a return (the old "retorno pendente") until it is done.
class Appointment < ApplicationRecord
  DESCRIPTION_MAX_LENGTH = 500
  REMIND_AGAIN_IN = 15.minutes
  LIST_LIMIT = 500

  belongs_to :account
  belongs_to :user
  belongs_to :created_by, class_name: 'User', optional: true
  belongs_to :contact
  belongs_to :conversation, optional: true

  enum :status, { pending: 0, done: 1 }

  validates :due_at, presence: true
  validates :description, presence: true, length: { maximum: DESCRIPTION_MAX_LENGTH }
  validate :records_of_the_account

  after_create_commit :flag_conversation
  # One callback for both: two after_*_commit with the same method keep only the last one
  after_commit :clear_conversation_flag, on: [:update, :destroy], if: -> { destroyed? || (saved_change_to_status? && done?) }

  scope :due_for_warning, -> { pending.where(notified_at: nil).where(arel_table[:due_at].lteq(Time.current)) }

  def finish!
    update!(status: :done, done_at: Time.current)
  end

  def remind_again!
    update!(due_at: Time.current + REMIND_AGAIN_IN, notified_at: nil)
  end

  def push_data
    {
      id: id, account_id: account_id, user_id: user_id, user_name: user.available_name,
      contact: { id: contact_id, name: contact.name, phone_number: contact.phone_number, thumbnail: contact.avatar_url },
      conversation_id: conversation&.display_id, conversation_status: conversation&.status,
      due_at: due_at.to_i, description: description, status: status, done_at: done_at&.to_i
    }
  end

  private

  def records_of_the_account
    errors.add(:contact, :invalid) if contact && contact.account_id != account_id
    errors.add(:conversation, :invalid) if conversation && conversation.account_id != account_id
  end

  def flag_conversation
    conversation&.flag_callback!(note: description.truncate(ConversationCallback::NOTE_MAX_LENGTH), user: user,
                                 due_at: due_at, appointment_id: id)
  end

  def clear_conversation_flag
    return unless conversation&.callback_pending?
    return unless conversation.additional_attributes.dig(ConversationCallback::CALLBACK_KEY, 'appointment_id') == id

    conversation.clear_callback!
    bring_conversation_back
  end

  # Done or removed before its time: the conversation taken out of the list until then
  # ("Tirar a conversa da minha lista até lá") comes back now
  def bring_conversation_back
    return unless conversation.snoozed? && conversation.snoozed_until.to_i == due_at.to_i

    conversation.update!(status: :open, snoozed_until: nil)
  end
end
