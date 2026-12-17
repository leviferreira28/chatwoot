# A message template created in KzChat (Settings › Modelos) and sent to Meta for approval.
# Keeps who created it, what was sent (payload, to correct a rejected one) and Meta's status,
# checked by Whatsapp::TemplateStatusPollJob while it is pending.
class TemplateSubmission < ApplicationRecord
  PENDING_STATUSES = %w[PENDING IN_APPEAL].freeze
  FINAL_STATUSES = %w[APPROVED REJECTED DISABLED PAUSED].freeze

  belongs_to :account
  belongs_to :inbox
  belongs_to :user, optional: true

  validates :name, :language, :category, :status, presence: true

  scope :pending, -> { where(status: PENDING_STATUSES) }

  def pending?
    PENDING_STATUSES.include?(status)
  end

  def push_data
    { id: id, inbox_id: inbox_id, name: name, language: language, category: category, status: status,
      rejected_reason: rejected_reason, payload: payload, created_at: created_at.to_i, user_name: user&.available_name }
  end
end
