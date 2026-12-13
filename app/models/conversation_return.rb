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
# Shown in the "Devoluções" report.
class ConversationReturn < ApplicationRecord
  KINDS = %w[manual timeout].freeze
  REASON_MAX_LENGTH = 200
  # Distribution doesn't give a returned conversation back to the same agent for this long
  NO_RETURN_TO_SAME_AGENT = 1.day

  belongs_to :account
  belongs_to :conversation
  belongs_to :user
  belongs_to :returned_by, class_name: 'User', optional: true
  belongs_to :inbox
  belongs_to :team, optional: true

  validates :kind, inclusion: { in: KINDS }
  validates :reason, presence: true, length: { maximum: REASON_MAX_LENGTH }, if: -> { kind == 'manual' }

  def self.returned_by_ids(conversation)
    where(conversation_id: conversation.id, kind: 'manual', created_at: NO_RETURN_TO_SAME_AGENT.ago..).distinct.pluck(:user_id)
  end

  def self.record!(conversation:, user_id:, kind:, reason: nil, returned_by: nil)
    create!(
      account_id: conversation.account_id, conversation: conversation, user_id: user_id, kind: kind,
      reason: reason, returned_by: returned_by, inbox_id: conversation.inbox_id, team_id: conversation.team_id
    )
  end
end
