require 'rails_helper'

RSpec.describe KzAuditable do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }

  before do
    Current.user = admin
    Current.remote_ip = '10.0.0.5'
  end

  after { Current.reset }

  it 'records who created, changed and deleted a record, with each field before and after' do
    team = create(:team, account: account, name: 'suporte', description: 'Geral')
    team.update!(description: 'Suporte técnico')
    team.destroy!

    entries = AuditEntry.where(record_type: 'Team', record_id: team.id).order(:id)
    expect(entries.pluck(:action)).to eq(%w[create update destroy])
    expect(entries.second).to have_attributes(user_id: admin.id, remote_ip: '10.0.0.5', screen: 'team', record_label: 'suporte')
    expect(entries.second.details).to eq('description' => ['Geral', 'Suporte técnico'])
  end

  it 'records nothing for a save that changes nothing audited' do
    team = create(:team, account: account)

    expect { team.update!(name: team.name) }.not_to change(AuditEntry, :count)
  end

  it 'lists each changed account setting' do
    account.update!(settings: account.settings.merge('greeting_message' => 'Olá'))

    expect(AuditEntry.find_by(screen: 'account', action: 'update').details).to eq('settings.greeting_message' => [nil, 'Olá'])
  end

  context 'with secrets' do
    around do |example|
      key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('hubsoft-setting-test-key-32-byte')])
      ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
    end

    it 'shows only that they changed' do
      AccountHubsoftSetting.create!(account: account, base_url: 'https://h.test', client_id: '1', client_secret: 'abc',
                                    username: 'u', password: 'p')

      details = AuditEntry.find_by(screen: 'hubsoft').details
      expect(details).to include('client_secret' => [nil, '••••••'], 'password' => [nil, '••••••'])
    end
  end

  it 'records a transfer made by a person in a conversation' do
    agent = create(:user, account: account, role: :agent)
    conversation = create(:conversation, account: account, assignee: nil)

    conversation.update!(assignee: agent)

    entry = AuditEntry.find_by(screen: 'conversation', action: 'transfer')
    expect(entry.details).to eq('assignee' => [nil, agent.available_name])
  end
end
