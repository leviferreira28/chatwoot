require 'rails_helper'

RSpec.describe ServiceReason do
  let(:account) { create(:account) }

  it 'keeps the name the agent uses in lowercase with underscores' do
    reason = account.service_reasons.create!(name: ' Internet Lenta ')

    expect(reason.name).to eq('internet_lenta')
  end

  it 'refuses a repeated name in the same account' do
    account.service_reasons.create!(name: 'segunda_via')

    expect(account.service_reasons.new(name: 'segunda_via')).not_to be_valid
  end

  it 'refuses a team of another account' do
    other_team = create(:team, account: create(:account))

    expect(account.service_reasons.new(name: 'duvidas', team_id: other_team.id)).not_to be_valid
  end

  describe '.import_kznet_template' do
    it 'creates the 27 KzNet reasons linked to the teams of the same name, once' do
      suporte = create(:team, account: account, name: 'suporte')

      expect(described_class.import_kznet_template(account)).to eq(27)
      expect(described_class.import_kznet_template(account)).to eq(0)

      reason = account.service_reasons.find_by!(name: 'internet_lenta')
      expect(reason).to have_attributes(team: suporte, label_title: 'internet_lenta', hubsoft_ticket_type_id: 29,
                                        hubsoft_order_type_id: 32, auto_close: false, instructions: '')
      expect(account.service_reasons.find_by!(name: 'segunda_via')).to have_attributes(team: nil, auto_close: true)
    end
  end

  it 'creates the label of the reason in the account when it does not exist' do
    account.service_reasons.create!(name: 'internet_lenta', label_title: 'Internet Lenta')
    account.service_reasons.create!(name: 'sem_acesso', label_title: 'internet_lenta')

    expect(account.labels.where(title: 'internet_lenta').count).to eq(1)
  end
end
