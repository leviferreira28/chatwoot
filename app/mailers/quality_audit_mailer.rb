# The month's quality audit reports (.zip of PDFs) to the recipients set in Relatórios ›
# Auditoria, from the installation's mail server
class QualityAuditMailer < ApplicationMailer
  def report(run, recipients)
    return unless smtp_config_set_or_development?

    @run = run
    @summary = QualityAudit::Summary.new(run.items.includes(:user, :team, :conversation)).to_h
    attachments[run.report.filename.to_s] = run.report.download
    mail(to: recipients, subject: I18n.t('quality_audit.email.subject', period: period, company: run.account.name)) do |format|
      format.html { render }
    end
  end

  private

  def period
    "#{I18n.l(@run.period_start, format: '%d/%m/%Y')} a #{I18n.l(@run.period_end, format: '%d/%m/%Y')}"
  end

  def liquid_locals
    super.merge(intro: I18n.t('quality_audit.email.intro', period: period, company: @run.account.name),
                average: @summary[:average] || '-', audited: @summary[:audited], criticals: @summary[:criticals].size,
                average_label: I18n.t('quality_audit.email.average'), audited_label: I18n.t('quality_audit.email.audited'),
                criticals_label: I18n.t('quality_audit.email.criticals'), note: I18n.t('quality_audit.email.note'))
  end
end
