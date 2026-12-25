require 'rails_helper'

RSpec.describe AgentTools::Kzchat::PedirLocalizacao do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Júlia') }
  let(:agent) { instance_double(AiAgent, id: 3, name: 'Júlia', avatar_url: '') }

  def delivered_parts
    delivery = AiAgents::Delivery.new(conversation)
    delivery.instance_variable_set(:@parts, [{ 'text' => 'Perfeito!' }, { 'text' => 'Toque em Enviar localização' }])
    allow(AiAgents::DeliveryJob).to receive(:perform_later)
    delivery.deliver!
    delivery.parts
  end

  it "puts WhatsApp's location button on the last balloon of the next reply, once" do
    result = AgentTools::Runner.new(context: context).perform('pedir_localizacao', {})

    expect(result['success']).to be(true)
    expect(delivered_parts.pluck('location_request')).to eq([nil, true])
    expect(delivered_parts.pluck('location_request')).to eq([nil, nil])
  end

  it 'sends the balloon with the location request for WhatsApp' do
    part = { 'text' => 'Toque em Enviar localização', 'agent_id' => agent.id, 'agent_name' => agent.name, 'location_request' => true }

    AiAgents::DeliveryJob.perform_now(conversation.id, [part], 0, nil)

    expect(conversation.messages.outgoing.last.content_attributes['kz_interactive']).to eq('type' => 'location_request')
  end

  it 'only describes the button in a test of the Tools screen' do
    test_context = AgentTools::Context.new(account: account, agent: 'Teste', simulate: true)

    result = AgentTools::Runner.new(context: test_context).perform('pedir_localizacao', {})

    expect(result['message']).to eq(I18n.t('agent_tools.tools.pedir_localizacao.simulado'))
  end
end
