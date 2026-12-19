require 'rails_helper'

RSpec.describe AiAgents::ContactName do
  it 'keeps the first name of a person, cleaned' do
    expect(described_class.first_name('Levi Ferreira 🚀')).to eq('Levi')
    expect(described_class.first_name('MARIA de jesus')).to eq('Maria')
    expect(described_class.first_name('Ana-Clara Souza')).to eq('Ana-Clara')
    expect(described_class.first_name('João de Deus')).to eq('João')
  end

  it 'gives no name for profiles that are not a person name' do
    [
      nil, '', '🙂🙂', 'levi_ferreira', 'jose123', 'Cliente', 'Barbeiro do Bairro', 'Dr. Carlos', 'Mecânico',
      'Loja do Zé', 'Cursos Bahia LTDA', 'Mamãe', 'Abençoada', 'Jesus', 'Jesus Cristo', 'Virgem Maria',
      'Nossa Senhora Aparecida', 'São Jorge', 'Aaaaa', 'X'
    ].each do |raw|
      expect(described_class.first_name(raw)).to be_nil, "expected no name for #{raw.inspect}"
    end
  end
end
