require 'rails_helper'

RSpec.describe AgentTools::Kzchat::ConsultarBaseConhecimento do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }

  def run(arguments, agent: 'Kaio', simulate: false)
    context = AgentTools::Context.new(account: account, conversation: conversation, agent: agent, simulate: simulate)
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

  it 'reads the items of every agent in a test' do
    result = run({ 'termo' => 'luz' }, simulate: true)

    expect(result['data']['itens'].pluck('titulo')).to contain_exactly('Luzes da ONU', 'Planos')
  end

  it 'filters by category and says when nothing is found' do
    result = run({ 'termo' => 'luz', 'categoria' => 'planos' }, simulate: true)

    expect(result['data']['itens']).to eq([])
    expect(result['message']).to eq(I18n.t('agent_tools.tools.consultar_base_conhecimento.nada_encontrado'))
  end
end
