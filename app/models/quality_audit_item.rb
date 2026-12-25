# == Schema Information
#
# Table name: quality_audit_items
#
#  id                   :bigint           not null, primary key
#  audio_limited        :boolean          default(FALSE), not null
#  classification       :string
#  critical             :boolean          default(FALSE), not null
#  error                :string
#  result               :jsonb            not null
#  score                :decimal(4, 1)
#  status               :string           default("pending"), not null
#  total_in_period      :integer
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#  conversation_id      :bigint           not null
#  quality_audit_run_id :bigint           not null
#  team_id              :bigint
#  user_id              :bigint
#

# One conversation of the month audited for one attendant: the AI's classification of each
# criterion, the score the system works out, the class (Excelente, Bom, Regular, Critico) and
# whether it had a critical failure.
class QualityAuditItem < ApplicationRecord
  STATUSES = %w[pending done failed].freeze

  belongs_to :run, class_name: 'QualityAuditRun', foreign_key: :quality_audit_run_id, inverse_of: :items
  belongs_to :conversation, optional: true
  belongs_to :user, optional: true
  belongs_to :team, optional: true

  validates :status, inclusion: { in: STATUSES }

  scope :done, -> { where(status: 'done') }
end
