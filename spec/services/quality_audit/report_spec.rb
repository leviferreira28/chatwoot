require 'rails_helper'

RSpec.describe QualityAudit::Report do
  let(:account) { create(:account, name: 'KzNet') }
  let(:team) { create(:team, account: account, name: 'Suporte') }
  let(:ana) { create(:user, account: account, name: 'Ana Souza') }
  let(:run) do
    account.quality_audit_runs.create!(period_start: Date.new(2026, 11, 1), period_end: Date.new(2026, 11, 30), status: 'finished')
  end
  let(:client) { instance_double(KzSignature::Client, html_pdf: '%PDF-1.4 relatorio') }

  before do
    conversation = audited_conversation(account, { ana => 2 })
    run.items.create!(account_id: account.id, conversation_id: conversation.id, user_id: ana.id, team_id: team.id, status: 'done',
                      score: 50, classification: 'Regular', total_in_period: 9,
                      result: { 'criterios' => [{ 'criterio' => 'Cordialidade', 'classificacao' => 'PARCIALMENTE CONFORME', 'nota' => 50 }] })
    allow(KzSignature::Client).to receive(:new).and_return(client)
  end

  # Without SMTP_ADDRESS at boot, config/initializers/mailer.rb switches the tests to sendmail
  around do |example|
    delivery_method = ActionMailer::Base.delivery_method
    ActionMailer::Base.delivery_method = :test
    example.run
  ensure
    ActionMailer::Base.delivery_method = delivery_method
  end

  it 'zips one PDF per team and one per attendant on the run and e-mails it to the recipients' do
    ready_quality_audit(account, recipients: 'supervisao@kznet.com.br')

    with_modified_env SMTP_ADDRESS: 'smtp.example.com' do
      expect { described_class.new(run).perform }.to change(ActionMailer::Base.deliveries, :count).by(1)
    end

    names = Zip::File.open_buffer(run.report.download).map(&:name)
    expect(names).to eq(['Time_Suporte.pdf', "Atendente_Ana_Souza_id#{ana.id}.pdf"])
    expect(client).to have_received(:html_pdf).with(include('Auditoria de atendimento — Time Suporte')).once
    expect(client).to have_received(:html_pdf).with(include('Auditoria individual — Ana Souza', 'Cordialidade')).once
    expect(ActionMailer::Base.deliveries.last.attachments.map(&:filename)).to eq(['Auditoria_2026-11.zip'])
    expect(run.reload.report_sent_at).to be_present
  end

  it 'keeps the reports to download, without e-mail, when nobody is set to get them' do
    ready_quality_audit(account)

    expect { described_class.new(run).perform }.not_to change(ActionMailer::Base.deliveries, :count)
    expect(run.reload.report).to be_attached
    expect(run.report_sent_at).to be_nil
  end
end
