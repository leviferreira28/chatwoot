require 'rails_helper'

RSpec.describe CallLogs::CreateService do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent, display_name: 'Bruno') }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999318329') }
  let!(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:started_at) { 5.minutes.ago.change(usec: 0) }

  def log_call(phone:, direction: 'inbound', status: 'answered', duration_seconds: 192)
    described_class.new(
      account: account, user: agent, phone: phone, direction: direction, status: status,
      duration_seconds: duration_seconds, started_at: started_at
    ).perform
  end

  it 'records the call and adds an activity to the latest conversation of the caller' do
    call_log = log_call(phone: '75999318329')

    expect(call_log).to have_attributes(
      user: agent, contact: contact, conversation: conversation, phone: '75999318329',
      direction: 'inbound', status: 'answered', duration_seconds: 192, started_at: started_at
    )
    activity = conversation.messages.activity.last
    expect(activity.content).to include('Bruno', '03:12')
  end

  it 'matches the number without the country code or the mobile 9' do
    expect(log_call(phone: '7599318329').conversation).to eq(conversation)
  end

  it 'records calls from unknown numbers without an activity' do
    expect { log_call(phone: '1133224455') }.not_to change(Message, :count)

    expect(CallLog.last).to have_attributes(phone: '1133224455', contact: nil, conversation: nil)
  end

  it 'describes missed outbound calls' do
    log_call(phone: '75999318329', direction: 'outbound', status: 'missed', duration_seconds: 0)

    expect(conversation.messages.activity.last.content)
      .to eq(I18n.t('call_logs.activity.outbound_missed', agent: 'Bruno', phone: '75999318329'))
  end
end
