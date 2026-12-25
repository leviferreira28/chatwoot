require 'rails_helper'

RSpec.describe QualityAudit::MonthlyJob do
  let(:account) { create(:account) }

  it 'starts the month before in the accounts that turned the audit on, skipping the others' do
    ready_quality_audit(account, enabled: true)
    ready_quality_audit(create(:account), enabled: false)

    travel_to Time.zone.parse('2026-12-01 07:10') do
      described_class.perform_now
    end

    expect(QualityAuditRun.pluck(:account_id, :period_start)).to eq([[account.id, Date.new(2026, 11, 1)]])
    expect(account.quality_audit_runs.first.status).to eq('finished')
  end
end
