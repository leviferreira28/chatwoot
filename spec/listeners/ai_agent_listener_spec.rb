require 'rails_helper'

RSpec.describe AiAgentListener do
  let(:conversation) { create(:conversation) }

  it 'forgets the AI session and what the tools learned when the conversation is resolved' do
    state = AgentConversationState.for_conversation(conversation)
    state.store!('ia' => { 'ativa' => true }, 'clientes' => [{ 'cliente_id' => '7' }], 'cliente_selecionado' => '7')

    described_class.instance.conversation_resolved(Events::Base.new('conversation.resolved', Time.zone.now, conversation: conversation))

    expect(state.reload.data).to eq({})
  end
end
