# == Schema Information
#
# Table name: ai_agent_inboxes
#
#  id          :bigint           not null, primary key
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  ai_agent_id :bigint           not null
#  inbox_id    :bigint           not null
#
# Indexes
#
#  index_ai_agent_inboxes_on_account_id   (account_id)
#  index_ai_agent_inboxes_on_ai_agent_id  (ai_agent_id)
#  index_ai_agent_inboxes_on_inbox_id     (inbox_id) UNIQUE
#

# A channel (inbox) the AI agents answer, and the agent that takes its first message. A
# channel without one is answered by people only, which is how the migration goes channel
# by channel.
class AiAgentInbox < ApplicationRecord
  belongs_to :account
  belongs_to :inbox
  belongs_to :ai_agent

  validates :inbox_id, uniqueness: true
  validate :same_account

  private

  def same_account
    errors.add(:inbox, :invalid) if inbox && inbox.account_id != account_id
    errors.add(:ai_agent, :invalid) if ai_agent && ai_agent.account_id != account_id
  end
end
