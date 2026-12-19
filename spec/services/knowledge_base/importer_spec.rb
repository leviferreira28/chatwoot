require 'rails_helper'

RSpec.describe KnowledgeBase::Importer do
  let(:account) { create(:account) }
  let(:rows) do
    [
      { 'titulo' => 'Planos Residenciais', 'conteudo' => "\n{\"planos\": [\"Start 100\"]}", 'formato' => 'json', 'categoria' => 'planos_residenciais',
        'agrupador' => 'planos', 'palavras_chave' => 'fibra, start', 'prioridade' => '40', 'agente' => 'comercial', 'ativo' => 'True' },
      { 'titulo' => 'Institucional', 'conteudo' => 'Lojas e horários.', 'formato' => 'texto', 'categoria' => 'empresa',
        'agrupador' => 'institucional', 'palavras_chave' => '', 'prioridade' => '30', 'agente' => 'todos', 'ativo' => 'False' }
    ]
  end

  it 'imports the rows of the n8n export once, in consulta mode' do
    result = described_class.new(account: account, data: { 'base_conhecimento_v2' => rows }).perform

    expect(result).to eq(created: 2, skipped: 0)
    expect(account.knowledge_articles.find_by!(title: 'Planos Residenciais'))
      .to have_attributes(content_format: 'json', category: 'planos_residenciais', agents: ['comercial'], priority: 40,
                          agent_mode: 'search', active: true, content: '{"planos": ["Start 100"]}')
    expect(account.knowledge_articles.find_by!(title: 'Institucional')).to have_attributes(content_format: 'text', active: false,
                                                                                            agents: ['todos'])
    expect(described_class.new(account: account, data: rows).perform).to eq(created: 0, skipped: 2)
  end

  it 'imports nothing when a row is invalid' do
    rows.first['conteudo'] = '{"planos": ['

    expect { described_class.new(account: account, data: rows).perform }.to raise_error(described_class::Error)
    expect(account.knowledge_articles.count).to eq(0)
  end

  it 'refuses a JSON without the list of items' do
    expect { described_class.new(account: account, data: { 'x' => 1 }).perform }.to raise_error(described_class::Error)
  end
end
