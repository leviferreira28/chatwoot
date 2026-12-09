require 'rails_helper'

RSpec.describe Voip::RecordingService do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent, display_name: 'Levi') }
  let(:contact) { create(:contact, account: account, phone_number: '+5575992511474') }
  let!(:conversation) { create(:conversation, account: account, contact: contact) }
  let(:hung_up_at) { Time.zone.parse('2026-12-09T20:46:54Z') }
  let!(:call_log) do
    CallLog.create!(account: account, user: agent, contact: contact, conversation: conversation, phone: '75992511474',
                    direction: :outbound, status: :answered, duration_seconds: 41, started_at: hung_up_at - 50.seconds)
  end
  let(:payload) do
    {
      event: 'call.recording', call_id: 'c5d341a2', sip_id: '605967f5_1002_wss', direction: 'outbound',
      from: { number: '1002', name: 'Levi2' }, to: { number: '075992511474' }, duration_seconds: 41, billsec: 41,
      timestamp: (hung_up_at + 54.seconds).iso8601, recording_url: 'https://cdn.vmixvoip.com.br/rec/1796849164.mp3',
      transcription: 'alô, teste da ligação'
    }.with_indifferent_access
  end

  around do |example|
    key_provider = ActiveRecord::Encryption::KeyProvider.new([ActiveRecord::Encryption::Key.new('sip-credential-test-key-32-bytes')])
    ActiveRecord::Encryption.with_encryption_context(key_provider: key_provider) { example.run }
  end

  before do
    AgentSipCredential.create!(account: account, user: agent, sip_username: '605967f5_1002_wss', sip_password: 'secret')
  end

  it 'attaches the recording and transcription to the call and notes it in the conversation' do
    described_class.new(account: account, payload: payload).perform

    expect(call_log.reload).to have_attributes(
      recording_url: 'https://cdn.vmixvoip.com.br/rec/1796849164.mp3', transcription: 'alô, teste da ligação', provider_call_id: 'c5d341a2'
    )
    note = conversation.messages.activity.last
    expect(note).to be_private
    expect(note.content).to include('alô, teste da ligação')
  end

  it 'handles the repeated event of the other call leg only once' do
    described_class.new(account: account, payload: payload).perform

    expect { described_class.new(account: account, payload: payload.merge(direction: 'inbound')).perform }
      .not_to change(Message, :count)
  end

  it 'ignores recordings of other agents or numbers' do
    described_class.new(account: account, payload: payload.merge(sip_id: 'unknown_wss')).perform
    described_class.new(account: account, payload: payload.merge(to: { number: '071999990000' })).perform

    expect(call_log.reload.recording_url).to be_nil
  end

  it 'ignores links that are not https' do
    described_class.new(account: account, payload: payload.merge(recording_url: 'javascript:alert(1)')).perform

    expect(call_log.reload.recording_url).to be_nil
  end
end
