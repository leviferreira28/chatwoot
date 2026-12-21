require 'rails_helper'

RSpec.describe AgentTools::PacedSendJob do
  let(:conversation) { create(:conversation) }
  let(:queue) { format(AgentTools::Sender::QUEUE_KEY, id: conversation.id) }

  def queue_text(content)
    Redis::Alfred.lpush(queue, { 'kind' => 'text', 'payload' => { 'content' => content } }.to_json)
  end

  after do
    Redis::Alfred.delete(queue)
    Redis::Alfred.delete(format(AgentTools::Sender::BUSY_KEY, id: conversation.id))
  end

  it 'sends the queued messages one after the other and then frees the AI reply' do
    queue_text('primeiro')
    queue_text('segundo')
    AgentTools::Sender.start_chain(conversation.id, 0)

    perform_enqueued_jobs(only: described_class) { described_class.perform_now(conversation.id) }

    expect(conversation.messages.outgoing.pluck(:content)).to eq(%w[primeiro segundo])
    expect(AgentTools::Sender.busy?(conversation)).to be(false)
  end

  it 'holds the first balloon of the AI reply while the tool is still sending' do
    AgentTools::Sender.start_chain(conversation.id, 0)

    expect { AiAgents::DeliveryJob.perform_now(conversation.id, [{ 'text' => 'Posso ajudar?' }], 0, nil) }
      .to have_enqueued_job(AiAgents::DeliveryJob)
    expect(conversation.messages.outgoing).to be_empty
  end
end
