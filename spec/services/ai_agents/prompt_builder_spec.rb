require 'rails_helper'

RSpec.describe AiAgents::PromptBuilder do
  let(:account) { create(:account, name: 'KzNet') }
  let(:katia) do
    account.ai_agents.create!(name: 'Katia', role: 'triagem', handoff_description: 'fatura e identificação',
                              prompt: 'Você faz a triagem.', internal_base: 'Fluxo de fatura.')
  end

  before do
    account.ai_agents.create!(name: 'Kaio', role: 'suporte', handoff_description: 'internet lenta, sem acesso')
    account.service_reasons.create!(name: 'segunda_via', description: 'Pedido de boleto.')
    account.knowledge_articles.create!(title: 'Financeiro', content: '{"pix": "chave", "vencimentos_ids_internos": [9]}',
                                       content_format: 'json', agent_mode: 'always', agents: ['triagem'])
    account.knowledge_articles.create!(title: 'Planos', content: 'Start 100.', agents: ['triagem'])
    account.knowledge_articles.create!(title: 'Luzes', content: 'LOS vermelha.', agent_mode: 'always', agents: ['suporte'])
  end

  it 'joins the system block, the agent texts and the items its role always reads' do
    result = described_class.new(agent: katia).perform

    expect(result[:prompt]).to include('Você é Katia', 'da KzNet', '- Kaio (suporte): internet lenta, sem acesso',
                                       '- segunda_via: Pedido de boleto.', 'Você faz a triagem.', 'Fluxo de fatura.', '"pix": "chave"')
    expect(result[:prompt]).not_to include('vencimentos_ids_internos', 'LOS vermelha')
    expect(result[:knowledge]).to eq(always: ['Financeiro'], search: ['Planos'])
    expect(result[:tokens]).to eq((result[:prompt].length / 4.0).ceil)
  end

  it 'puts the other agents where the prompt asks for them' do
    katia.update!(prompt: "Agentes:\n{{agentes_disponiveis}}\nFim.")

    prompt = described_class.new(agent: katia).perform[:prompt]

    expect(prompt).to include("Agentes:\n- Kaio (suporte)")
    expect(prompt).not_to include('# Outros agentes')
  end

  it 'fills the context of the conversation when given' do
    prompt = described_class.new(agent: katia, context: { 'phone' => '5577999990000' }).perform[:prompt]

    expect(prompt).to include('Telefone do cliente: 5577999990000')
  end
end
