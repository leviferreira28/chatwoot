require 'rails_helper'

describe MetaReports::ServiceQuota do
  let(:rate) { Whatsapp::MetaRates.for('SERVICE') }
  let(:december) { Date.new(2026, 12, 1) }

  it 'charges nothing and saves nothing while the number stays within its free tier' do
    quota = described_class.new(counts: { [1, false, december] => 400, [1, true, december] => 500 })

    expect(quota.official_cost).to eq(0)
    expect(quota.saving).to eq(0)
  end

  it 'saves the linked messages that would have gone past the free tier' do
    quota = described_class.new(counts: { [1, false, december] => 400, [1, true, december] => 3000 })

    expect(quota.official_cost).to eq(0)
    expect(quota.saving).to be_within(0.0001).of(2400 * rate)
  end

  it 'charges the official messages past the tier and gives each number and month its own tier' do
    quota = described_class.new(counts: {
                                  [1, false, december] => 1500, [1, true, december] => 100,
                                  [2, false, december] => 900, [1, false, december.next_month] => 1000
                                })

    expect(quota.official_cost).to be_within(0.0001).of(500 * rate)
    expect(quota.saving).to be_within(0.0001).of(100 * rate)
  end
end
