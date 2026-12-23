# == Schema Information
#
# Table name: conversation_returns
#
#  id              :bigint           not null, primary key
#  kind            :string           not null
#  reason          :string
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  conversation_id :bigint           not null
#  inbox_id        :bigint           not null
#  returned_by_id  :bigint
#  team_id         :bigint
#  user_id         :bigint           not null
#
# Indexes
#
#  index_conversation_returns_on_account_id_and_created_at       (account_id,created_at)
#  index_conversation_returns_on_conversation_id_and_created_at  (conversation_id,created_at)
#

# Audit record of a conversation going back to the queue from an agent (user): "Devolver"
# with a reason (manual, by the agent or a supervisor) or not started in time (timeout).
# Shown in the "Devoluções" report and noted in the conversation itself.
class ConversationReturn < ApplicationRecord
  KINDS = %w[manual timeout].freeze
  REASON_MAX_LENGTH = 200
  # Distribution doesn't give a returned conversation back to the same agent for this long
  NO_RETURN_TO_SAME_AGENT = 1.day
  # After this many timeouts with the same agent the same day, distribution stops giving the
  # conversation back to them, even when nobody else is free (it waits in the queue)
  TIMEOUTS_BEFORE_GIVING_UP = 2

  belongs_to :account
  belongs_to :conversation
  belongs_to :user
  belongs_to :returned_by, class_name: 'User', optional: true
  belongs_to :inbox
  belongs_to :team, optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :reason, presence: true, length: { maximum: REASON_MAX_LENGTH }, if: -> { kind == 'manual' }

  after_create_commit :note_in_conversation, :audit_return

  def self.returned_by_ids(conversation)
    where(conversation_id: conversation.id, kind: 'manual', created_at: NO_RETURN_TO_SAME_AGENT.ago..).distinct.pluck(:user_id)
  end

  def self.timed_out_too_often_ids(conversation)
    timeouts_by_agent = where(conversation_id: conversation.id, kind: 'timeout', created_at: NO_RETURN_TO_SAME_AGENT.ago..).group(:user_id).count
    timeouts_by_agent.select { |_user_id, timeouts| timeouts >= TIMEOUTS_BEFORE_GIVING_UP }.keys
  end

  def activity_text
    agent = user.available_name
    return I18n.t('conversations.queue_return.timeout_activity', agent: agent) if kind == 'timeout'
    return I18n.t('conversations.queue_return.activity', agent: agent, reason: reason) if returned_by.nil? || returned_by_id == user_id

    I18n.t('conversations.queue_return.activity_by', by: returned_by.available_name, agent: agent, reason: reason)
  end

  def self.record!(conversation:, user_id:, kind:, reason: nil, returned_by: nil)
    create!(
      account_id: conversation.account_id, conversation: conversation, user_id: user_id, kind: kind,
      reason: reason, returned_by: returned_by, inbox_id: conversation.inbox_id, team_id: conversation.team_id
    )
  end

  private

  def audit_return
    details = { 'agent' => [user.available_name, nil] }
    details['reason'] = [nil, reason] if reason.present?
    conversation.audit_action!(kind == 'timeout' ? 'accept_timeout' : 'return_to_queue', details)
  end

  def note_in_conversation
    conversation.messages.create!(account_id: account_id, inbox_id: inbox_id, message_type: :activity, content: activity_text)
  end
end
