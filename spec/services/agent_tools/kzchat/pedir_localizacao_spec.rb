require 'rails_helper'

RSpec.describe AgentTools::Kzchat::PedirLocalizacao do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:context) { AgentTools::Context.new(account: account, conversation: conversation, agent: 'Júlia') }
  let(:agent) { instance_double(AiAgent, id: 3, name: 'Júlia', avatar_url: '') }

  def delivered_parts(on = conversation)
    delivery = AiAgents::Delivery.new(on)
    delivery.instance_variable_set(:@parts, [{ 'text' => 'Perfeito!' }, { 'text' => 'Me envie a localização ou o endereço', 'agent_id' => 3 }])
    allow(AiAgents::DeliveryJob).to receive(:perform_later)
    delivery.deliver!
    delivery.parts
  end

  it "sends WhatsApp's location button in a balloon of its own after the text, once" do
    channel = create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
    official = create(:conversation, account: account, inbox: channel.inbox)
    official_context = AgentTools::Context.new(account: account, conversation: official, agent: 'Júlia')

    expect(AgentTools::Runner.new(context: official_context).perform('pedir_localizacao', {})['success']).to be(true)
    parts = delivered_parts(official)
    expect(parts.pluck('location_request')).to eq([nil, nil, true])
    expect(parts.last).to include('text' => I18n.t('ai_agents.location_button_text'), 'agent_id' => 3)
    expect(delivered_parts(official).size).to eq(2)
  end

  it 'keeps only the text on channels without the button' do
    AgentTools::Runner.new(context: context).perform('pedir_localizacao', {})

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
