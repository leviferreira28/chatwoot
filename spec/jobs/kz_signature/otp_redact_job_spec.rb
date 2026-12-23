require 'rails_helper'

RSpec.describe KzSignature::OtpRedactJob do
  let(:conversation) { create(:conversation) }
  let(:message) { create(:message, conversation: conversation, message_type: :outgoing, content: 'Seu código é *123456*') }

  it 'waits until the channel sent the code, then hides it from the team' do
    expect { described_class.perform_now(message.id) }.to have_enqueued_job(described_class).with(message.id, 2)
    expect(message.reload.content).to include('123456')

    message.update!(source_id: 'wamid.1')
    described_class.perform_now(message.id, 2)
    expect(message.reload.content).not_to include('123456')
  end
end
