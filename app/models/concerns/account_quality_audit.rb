# The account's monthly quality audit of the attendances (Relatórios › Auditoria)
module AccountQualityAudit
  extend ActiveSupport::Concern

  included do
    has_one :quality_audit_setting, dependent: :destroy_async
    has_many :quality_audit_runs, dependent: :destroy_async
  end
end
