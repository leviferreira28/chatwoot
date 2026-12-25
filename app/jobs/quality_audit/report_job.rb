# The finished run's reports: the PDFs zipped on the run and, when there are recipients, the
# e-mail with the .zip
class QualityAudit::ReportJob < ApplicationJob
  queue_as :low

  def perform(run_id)
    run = QualityAuditRun.find_by(id: run_id)
    return if run.nil? || run.status != 'finished'

    QualityAudit::Report.new(run).perform
  end
end
