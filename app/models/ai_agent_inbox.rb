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
# by channel. Locked: a channel answered by one agent is not handed to another (turn it off
# there first), and a channel that sends for a hybrid one (its transport) never gets an
# agent: the AI answers on the hybrid channel itself.
class AiAgentInbox < ApplicationRecord
  belongs_to :account
  belongs_to :inbox
  belongs_to :ai_agent

  validates :inbox_id, uniqueness: true
  validate :same_account
  validate :not_a_hybrid_transport
  validate :kept_by_its_agent, on: :update

  private

  def same_account
    errors.add(:inbox, :invalid) if inbox && inbox.account_id != account_id
    errors.add(:ai_agent, :invalid) if ai_agent && ai_agent.account_id != account_id
  end

  def not_a_hybrid_transport
    hybrid = inbox&.hybrid_whatsapp_channels&.first
    return if hybrid.nil?

    errors.add(:base, I18n.t('ai_agents.channels.transport', channel: inbox.name, hybrid: hybrid.inbox.name))
  end

  def kept_by_its_agent
    return unless ai_agent_id_changed? && ai_agent_id_was.present?

    errors.add(:base, I18n.t('ai_agents.channels.taken', channel: inbox.name, agent: AiAgent.find_by(id: ai_agent_id_was)&.name))
  end
end
