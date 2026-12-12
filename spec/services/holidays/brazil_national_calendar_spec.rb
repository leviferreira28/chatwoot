require 'rails_helper'

describe Holidays::BrazilNationalCalendar do
  it 'places Good Friday two days before Easter' do
    expect(described_class.easter(2026)).to eq(Date.new(2026, 4, 5))
    expect(described_class.for(2026).find { |holiday| holiday[:name] == 'Paixão de Cristo' }[:date]).to eq(Date.new(2026, 4, 3))
  end

  it 'lists the ten national holidays in date order' do
    holidays = described_class.for(2027)

    expect(holidays.size).to eq(10)
    expect(holidays.pluck(:date)).to eq(holidays.pluck(:date).sort)
  end
end
