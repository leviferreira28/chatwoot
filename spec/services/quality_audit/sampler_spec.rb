require 'rails_helper'

RSpec.describe QualityAudit::Sampler do
  let(:account) { create(:account) }
  let(:ana) { create(:user, account: account, role: :agent, name: 'Ana') }
  let(:bia) { create(:user, account: account, role: :agent, name: 'Bia') }
  let(:period) { QualityAudit::Period.new(Date.new(2026, 11, 1)) }
  let(:run) { account.quality_audit_runs.create!(period_start: period.first_day, period_end: period.last_day) }
  let(:in_month) { Time.zone.parse('2026-11-15 12:00') }

  def sample(setting)
    described_class.new(run: run, setting: setting, period: period).perform
    run.items.reload
  end

  it 'draws the resolved conversations of the month where the attendant replied at least min_replies times' do
    setting = ready_quality_audit(account, min_replies: 3, excluded_user_ids: [bia.id])
    audited = audited_conversation(account, { ana => 3, bia => 5 }, last_message_at: in_month)
    audited_conversation(account, { ana => 2 }, last_message_at: in_month)
    audited_conversation(account, { ana => 4 }, last_message_at: Time.zone.parse('2026-12-01 03:30'))

    items = sample(setting)

    expect(items.map { |item| [item.conversation_id, item.user_id, item.total_in_period] }).to eq([[audited.id, ana.id, 1]])
    expect(run.reload.items_count).to eq(1)
  end

  it 'takes up to sample_size per attendant, drawing the same conversations again' do
    setting = ready_quality_audit(account, min_replies: 1, sample_size: 2)
    3.times { audited_conversation(account, { ana => 1 }, last_message_at: in_month) }

    first = sample(setting).map(&:conversation_id)
    run.items.delete_all

    expect(first.size).to eq(2)
    expect(sample(setting).map(&:conversation_id)).to match_array(first)
    expect(run.items.first.total_in_period).to eq(3)
  end
end
