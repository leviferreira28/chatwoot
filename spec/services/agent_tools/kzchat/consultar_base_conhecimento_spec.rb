require 'rails_helper'

RSpec.describe AgentTools::Kzchat::ConsultarBaseConhecimento do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }

  def run(arguments, agent: 'Kaio', role: nil, simulate: false)
    context = AgentTools::Context.new(account: account, conversation: conversation, agent: agent, agent_role: role, simulate: simulate)
    AgentTools::Runner.new(context: context).perform('consultar_base_conhecimento', arguments)
  end

  before do
    account.knowledge_articles.create!(title: 'Luzes da ONU', content: 'Luz LOS vermelha: fibra rompida.', category: 'suporte_luzes',
                                       agents: ['kaio'])
    account.knowledge_articles.create!(title: 'Planos', content: 'Luz verde no plano Start.', agents: ['julia'])
    account.knowledge_articles.create!(title: 'Financeiro', content: 'Luz cortada por débito.', agent_mode: 'always')
  end

  it 'finds the consulta items the agent reads' do
    result = run({ 'termo' => 'luz vermelha' })

    expect(result['success']).to be(true)
    expect(result['data']['itens'].pluck('titulo')).to eq(['Luzes da ONU'])
  end

  it 'finds the items marked for the agent role' do
    account.knowledge_articles.create!(title: 'Planos Residenciais', content: 'Luz grátis na fibra.', agents: ['comercial'])

    expect(run({ 'termo' => 'luz' }, agent: 'Júlia', role: 'comercial')['data']['itens'].pluck('titulo')).to include('Planos Residenciais')
  end

  it 'reads the items of every agent in a test' do
    result = run({ 'termo' => 'luz' }, simulate: true)

    expect(result['data']['itens'].pluck('titulo')).to contain_exactly('Luzes da ONU', 'Planos')
  end

  it 'brings the best item and only the next ones that fit the budget' do
    account.knowledge_articles.create!(title: 'Planos Residenciais', content: "Luz #{'a' * 12_000}", agents: ['kaio'])
    account.knowledge_articles.create!(title: 'Planos Combo', content: "Luz #{'b' * 9_000}", agents: ['kaio'])

    items = run({ 'termo' => 'luz' })['data']['itens']

    expect(items.sum { |item| item['conteudo'].length }).to be <= described_class::BUDGET
    expect(items).not_to be_empty
  end

  it 'filters by category and says when nothing is found' do
    result = run({ 'termo' => 'luz', 'categoria' => 'planos' }, simulate: true)

    expect(result['data']['itens']).to eq([])
    expect(result['message']).to eq(I18n.t('agent_tools.tools.consultar_base_conhecimento.nada_encontrado'))
  end
end
