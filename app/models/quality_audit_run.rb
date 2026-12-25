# == Schema Information
#
# Table name: quality_audit_runs
#
#  id             :bigint           not null, primary key
#  error          :string
#  finished_at    :datetime
#  items_count    :integer          default(0), not null
#  kind           :string           default("agents"), not null
#  period_end     :date             not null
#  period_start   :date             not null
#  report_sent_at :datetime
#  status         :string           default("running"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint           not null
#

# One month of the quality audit of one kind (agents: the human attendants), with its audited
# conversations (items) and, once all are done, the reports' .zip of PDFs.
class QualityAuditRun < ApplicationRecord
  KINDS = %w[agents].freeze
  STATUSES = %w[running finished failed].freeze

  belongs_to :account
  has_many :items, class_name: 'QualityAuditItem', dependent: :delete_all
  has_one_attached :report

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :period_start, uniqueness: { scope: [:account_id, :kind] }

  scope :latest_first, -> { order(period_start: :desc) }

  def running?
    status == 'running'
  end

  # All the items audited or failed: the run finishes and its reports go out
  def complete?
    items.where(status: 'pending').none?
  end
end
