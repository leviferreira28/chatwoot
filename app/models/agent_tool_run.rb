# One call of an AI agent's tool: which tool, by which agent, in which conversation, how it
# ended and how long it took. The input is kept short and without secrets.
class AgentToolRun < ApplicationRecord
  STATUSES = %w[success refused failed blocked].freeze
  LIST_LIMIT = 100

  belongs_to :account
  belongs_to :conversation, optional: true
  belongs_to :user, optional: true

  validates :tool, presence: true
  validates :status, inclusion: { in: STATUSES }

  scope :latest, -> { order(created_at: :desc).limit(LIST_LIMIT) }
end
