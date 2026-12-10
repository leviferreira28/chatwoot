# == Schema Information
#
# Table name: scheduled_messages
#
#  id              :bigint           not null, primary key
#  content         :text             not null
#  error           :string
#  send_at         :datetime         not null
#  status          :integer          default("pending"), not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  conversation_id :bigint           not null
#  message_id      :bigint
#  user_id         :bigint           not null
#
# Indexes
#
#  index_scheduled_messages_on_account_id          (account_id)
#  index_scheduled_messages_on_conversation_id     (conversation_id)
#  index_scheduled_messages_on_status_and_send_at  (status,send_at)
#  index_scheduled_messages_on_user_id             (user_id)
#

# A message an agent wrote to go out by itself later in the conversation
class ScheduledMessage < ApplicationRecord
  belongs_to :account
  belongs_to :conversation
  belongs_to :user

  enum :status, { pending: 0, sent: 1, failed: 2, cancelled: 3 }

  validates :content, presence: true, length: { maximum: 4096 }
  validates :send_at, presence: true
  validate :send_at_in_the_future, on: :create

  scope :due, -> { pending.where(send_at: ..Time.current) }

  private

  def send_at_in_the_future
    errors.add(:send_at, I18n.t('errors.scheduled_messages.past')) if send_at.present? && send_at <= Time.current
  end
end
