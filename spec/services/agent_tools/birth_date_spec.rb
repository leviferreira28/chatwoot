require 'rails_helper'

RSpec.describe AgentTools::BirthDate do
  it 'reads a birth date however the customer typed it' do
    ['26/01/87', '26 01 87', '26-01-1987', '260187', '26011987', '1987-01-26'].each do |typed|
      expect(described_class.parse(typed)).to eq(Date.new(1987, 1, 26))
    end
  end

  it 'puts a two-digit year in this century only when it is not in the future, and refuses what is not a date' do
    expect(described_class.parse('05/03/05')).to eq(Date.new(2005, 3, 5))
    expect(described_class.parse('31/02/1990')).to be_nil
    expect(described_class.parse('amanhã')).to be_nil
  end
end
