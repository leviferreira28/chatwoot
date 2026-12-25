require 'zip'

# The finished run's reports, as the n8n auditor made them: one PDF per team and one per
# attendant (the kzsign service turns the HTML into PDF), zipped and kept on the run, and the
# e-mail with the .zip to the recipients set in Relatórios › Auditoria.
class QualityAudit::Report
  pattr_initialize :run

  def perform
    run.report.attach(io: StringIO.new(zip), filename: "Auditoria_#{run.period_start.strftime('%Y-%m')}.zip", content_type: 'application/zip')
    deliver
  rescue KzSignature::Client::Error => e
    run.update!(error: e.message.truncate(250))
  end

  private

  def items
    @items ||= run.items.includes(:user, :team, :conversation).to_a
  end

  # [file name, page] of every PDF: the teams first, then the attendants
  def pages
    done = items.select { |item| item.status == 'done' }
    team_pages(done) + agent_pages(done)
  end

  def team_pages(done)
    done.group_by(&:team).map do |team, list|
      # Chatwoot keeps team names in lower case
      name = team&.name&.titleize || I18n.t('quality_audit.no_team')
      ["Time_#{slug(name)}", 'team', page(name, list)]
    end
  end

  def agent_pages(done)
    done.group_by(&:user).map do |user, list|
      name = user&.name.to_s
      ["Atendente_#{slug(name)}_id#{user&.id}", 'agent', page(name, list)]
    end
  end

  def page(title, list)
    QualityAudit::ReportPage.new(run: run, title: title, items: list)
  end

  def zip
    client = KzSignature::Client.new
    Zip::OutputStream.write_buffer do |stream|
      pages.each do |name, template, page|
        stream.put_next_entry("#{name}.pdf")
        stream.write(client.html_pdf(ApplicationController.render(template: "quality_audit/#{template}", layout: false, locals: { page: page })))
      end
    end.string
  end

  def deliver
    setting = QualityAuditSetting.for(run.account)
    return if setting.recipient_list.empty? || !QualityAuditMailer.new.smtp_config_set_or_development?

    QualityAuditMailer.report(run, setting.recipient_list).deliver_now
    run.update!(report_sent_at: Time.current)
  end

  def slug(text)
    I18n.transliterate(text.to_s).gsub(/[^A-Za-z0-9]+/, '_').gsub(/\A_|_\z/, '').presence || 'x'
  end
end
