require 'rails_helper'

RSpec.describe AgentToolSetting do
  let(:account) { create(:account) }

  it 'uses the defaults while nothing is set' do
    setting = described_class.for(account)

    expect(setting.number('desbloqueio_dias')).to eq(2)
    expect(setting.number('max_contratos')).to eq(6)
    expect(setting.kzplay_terms).to eq(%w[kzplay cdntv])
    expect(setting.enabled?('reiniciar_cpe')).to be(true)
  end

  it 'refuses a number outside its range and an unknown tool' do
    setting = described_class.for(account)
    setting.assign_attributes(config: { 'desbloqueio_dias' => '40' }, disabled_tools: ['nao_existe'])

    expect(setting).not_to be_valid
    expect(setting.errors[:config].first).to include('desbloqueio_dias')
    expect(setting.errors[:disabled_tools].first).to include('nao_existe')
  end

  it 'keeps a saved number and a turned-off tool' do
    described_class.for(account).update!(config: { 'desbloqueio_dias' => '5' }, disabled_tools: ['reiniciar_cpe'])
    setting = described_class.for(account)

    expect(setting.number('desbloqueio_dias')).to eq(5)
    expect(setting.enabled?('reiniciar_cpe')).to be(false)
  end
end
