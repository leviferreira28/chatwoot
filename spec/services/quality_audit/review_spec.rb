require 'rails_helper'

RSpec.describe QualityAudit::Review do
  let(:account) { create(:account) }
  let(:ana) { create(:user, account: account, name: 'Ana') }
  let(:setting) { ready_quality_audit(account, company_rules: 'Informar a fidelidade na troca de plano') }
  let(:run) { account.quality_audit_runs.create!(period_start: Date.new(2026, 11, 1), period_end: Date.new(2026, 11, 30)) }
  let(:item) do
    conversation = audited_conversation(account, { ana => 2 })
    run.items.create!(account_id: account.id, conversation_id: conversation.id, user_id: ana.id)
  end
  let(:completion) { instance_double(QualityAudit::Completion) }

  before { allow(QualityAudit::Completion).to receive(:new).and_return(completion) }

  it 'works out the score from the criteria (N/A out of the average) and sends the company rules' do
    allow(completion).to receive(:perform).and_return("Segue:\n#{audit_answer(classification: 'PARCIALMENTE CONFORME')}")

    described_class.new(item, setting).perform

    expect(item.reload).to have_attributes(status: 'done', score: 50, classification: 'Regular', critical: false)
    expect(item.result['criterios'].pluck('nota')).to eq([50, 50, nil])
    expect(QualityAudit::Completion).to have_received(:new).with(hash_including(model: 'gpt-test',
                                                                               system: include('Informar a fidelidade na troca de plano')))
  end

  it 'makes a critical failure Critico whatever the average' do
    allow(completion).to receive(:perform).and_return(audit_answer(critical: true))

    described_class.new(item, setting).perform

    expect(item.reload).to have_attributes(score: 100, classification: 'Critico', critical: true)
    expect(item.result['falha_critica_descricao']).to eq('Alterou o plano sem confirmar a titularidade')
  end

  it 'refuses an answer that is not the audit' do
    allow(completion).to receive(:perform).and_return('Não consegui avaliar')

    expect { described_class.new(item, setting).perform }.to raise_error(QualityAudit::Review::Error)
    expect(item.reload.status).to eq('pending')
  end
end
