# == Schema Information
#
# Table name: conversation_ai_logs
#
#  id              :bigint           not null, primary key
#  details         :jsonb            not null
#  kind            :string           default("step"), not null
#  title           :string           not null
#  created_at      :datetime         not null
#  account_id      :bigint           not null
#  conversation_id :bigint           not null
#
# Indexes
#
#  index_conversation_ai_logs_on_account_id                      (account_id)
#  index_conversation_ai_logs_on_conversation_id_and_created_at  (conversation_id,created_at)
#

# What the AI agent (n8n) did in a conversation: steps, tools it called, handoffs and
# errors, written by the flow through the API and shown to the agents
class ConversationAiLog < ApplicationRecord
  KINDS = %w[step tool handoff error].freeze

  belongs_to :account
  belongs_to :conversation

  validates :kind, inclusion: { in: KINDS }
  validates :title, presence: true, length: { maximum: 255 }
  validate :details_size

  private

  def details_size
    errors.add(:details, I18n.t('errors.ai_logs.details_too_large')) if details.to_json.bytesize > 20.kilobytes
  end
end
