require 'rails_helper'

RSpec.describe AiAgents::ReplyJob do
  let(:conversation) { create(:conversation) }

  def incoming
    create(:message, conversation: conversation, account: conversation.account, inbox: conversation.inbox, message_type: :incoming)
  end

  it 'runs only for the latest customer message, so messages in a row get one answer' do
    first = incoming
    last = incoming
    turn = instance_double(AiAgents::Turn, waiting_transcription?: false, perform: nil)
    allow(AiAgents::Turn).to receive(:new).and_return(turn)

    described_class.perform_now(conversation.id, first.id)
    expect(turn).not_to have_received(:perform)

    described_class.perform_now(conversation.id, last.id)
    expect(turn).to have_received(:perform).once
  end

  it 'waits for an audio still being transcribed' do
    message = incoming
    allow(AiAgents::Turn).to receive(:new).and_return(instance_double(AiAgents::Turn, waiting_transcription?: true))

    expect { described_class.perform_now(conversation.id, message.id) }
      .to have_enqueued_job(described_class).with(conversation.id, message.id, 1)
  end
end
