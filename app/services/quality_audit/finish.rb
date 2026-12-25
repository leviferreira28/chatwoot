# Once every conversation of the run is audited (or failed), the run finishes and its reports
# are made and sent. The lock keeps two audits ending together from finishing it twice.
class QualityAudit::Finish
  pattr_initialize :run

  def perform
    finished = run.with_lock do
      done = run.running? && run.complete?
      run.update!(status: 'finished', finished_at: Time.current) if done
      done
    end
    QualityAudit::ReportJob.perform_later(run.id) if finished
  end
end
