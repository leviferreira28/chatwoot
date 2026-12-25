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

    expect(result[:prompt]).to include('Você é Katia', 'da KzNet', '- `suporte` (Kaio): internet lenta, sem acesso',
                                       '- segunda_via: Pedido de boleto.', 'Você faz a triagem.', 'Fluxo de fatura.', '"pix": "chave"')
    expect(result[:prompt]).not_to include('vencimentos_ids_internos', 'LOS vermelha')
    expect(result[:knowledge]).to eq(always: ['Financeiro'], search: ['Planos'])
    expect(result[:tokens]).to eq((result[:prompt].length / 4.0).ceil)
    expect(result[:prompt].index('# Contexto técnico')).to be > result[:prompt].index('"pix": "chave"')
  end

  it 'puts the other agents where the prompt asks for them' do
    katia.update!(prompt: "Agentes:\n{{agentes_disponiveis}}\nFim.")

    prompt = described_class.new(agent: katia).perform[:prompt]

    expect(prompt).to include("Agentes:\n- `suporte` (Kaio)")
    expect(prompt).not_to include('# Equipe de agentes')
  end

  it 'fills the context variables in the conversation and keeps them as variables in the preview' do
    katia.update!(prompt: 'Informe o protocolo {{protocolo}} ao cliente da {{ empresa }}.')

    preview = described_class.new(agent: katia).perform[:prompt]
    filled = described_class.new(agent: katia, context: { 'protocolo' => '2026121900042', 'telefone' => '5577999990000' }).perform[:prompt]

    expect(preview).to include('protocolo: {{protocolo}}', 'Informe o protocolo {{protocolo}} ao cliente da KzNet.')
    expect(filled).to include('protocolo: 2026121900042', 'telefone_cliente: 5577999990000', 'Informe o protocolo 2026121900042')
  end

  it 'offers the due days set in Ferramentas' do
    AgentToolSetting.for(account).update!(config: { 'vencimentos' => { '20' => '6', '5' => '9', '10' => '4' } })
    katia.update!(prompt: 'Qual vencimento prefere: {{vencimentos}}?')

    expect(described_class.new(agent: katia).perform[:prompt]).to include('Qual vencimento prefere: *5*, *10* ou *20*?')
  end

  it 'names the other agents by their role' do
    katia.update!(prompt: 'Técnico vai para {{agente_suporte}}; comercial para {{agente_comercial}}; eu sou {{agente_triagem}}.')

    prompt = described_class.new(agent: katia).perform[:prompt]

    expect(prompt).to include('Técnico vai para Kaio; comercial para {{agente_comercial}}; eu sou Katia.')
  end
end
