require 'rails_helper'

RSpec.describe CallLogs::CreateService do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent, display_name: 'Bruno') }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999318329') }
  let!(:conversation) { create(:conversation, account: account, contact: contact) }

  def log_call(phone:, direction: 'inbound', status: 'answered', duration_seconds: 192)
    described_class.new(
      account: account, user: agent, phone: phone, direction: direction, status: status, duration_seconds: duration_seconds
    ).perform
  end

  it 'adds an activity to the latest conversation of the caller' do
    message = log_call(phone: '75999318329')

    expect(message.conversation).to eq(conversation)
    expect(message).to be_activity
    expect(message.content).to include('Bruno', '03:12')
  end

  it 'matches the number without the country code or the mobile 9' do
    expect(log_call(phone: '7599318329')&.conversation).to eq(conversation)
  end

  it 'does nothing when no contact has that number' do
    expect(log_call(phone: '1133224455')).to be_nil
  end

  it 'describes missed outbound calls' do
    message = log_call(phone: '75999318329', direction: 'outbound', status: 'missed', duration_seconds: 0)

    expect(message.content).to eq(I18n.t('call_logs.activity.outbound_missed', agent: 'Bruno', phone: '75999318329'))
  end
end
