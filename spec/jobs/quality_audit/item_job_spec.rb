require 'rails_helper'

RSpec.describe QualityAudit::ItemJob do
  let(:account) { create(:account) }
  let(:ana) { create(:user, account: account, name: 'Ana') }
  let(:run) { account.quality_audit_runs.create!(period_start: Date.new(2026, 11, 1), period_end: Date.new(2026, 11, 30), items_count: 1) }
  let(:item) do
    run.items.create!(account_id: account.id, conversation_id: audited_conversation(account, { ana => 2 }).id, user_id: ana.id)
  end
  let(:completion) { instance_double(QualityAudit::Completion) }

  before do
    ready_quality_audit(account)
    allow(QualityAudit::Completion).to receive(:new).and_return(completion)
  end

  it 'audits the conversation and, being the last one, finishes the run and queues its reports' do
    allow(completion).to receive(:perform).and_return(audit_answer)

    expect { described_class.perform_now(item.id) }.to have_enqueued_job(QualityAudit::ReportJob).with(run.id)
    expect(item.reload.status).to eq('done')
    expect(run.reload).to have_attributes(status: 'finished', finished_at: be_present)
  end

  it 'tries the AI again and then leaves the conversation out as failed, with the reason' do
    allow(completion).to receive(:perform).and_raise(Credentials::ChatCompletion::Error, '429: rate limit')
    job = described_class.new(item.id)

    expect { job.perform_now }.to have_enqueued_job(described_class).with(item.id)
    job.executions = described_class::ATTEMPTS
    job.perform_now

    expect(item.reload).to have_attributes(status: 'failed', error: '429: rate limit')
    expect(run.reload.status).to eq('finished')
  end
end
