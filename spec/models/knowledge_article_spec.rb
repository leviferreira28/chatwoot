require 'rails_helper'

RSpec.describe KnowledgeArticle do
  let(:account) { create(:account) }

  it 'splits its text into chunks by paragraph and finds them by any word of the question' do
    stub_const('KnowledgeArticle::CHUNK_SIZE', 60)
    article = account.knowledge_articles.create!(title: 'Promessa de pagamento', content: <<~TEXT)
      A promessa libera o serviço suspenso por até 7 dias.

      Só pode ser feita uma vez por mês, depois da fatura vencida.

      Planos de 500 mega custam R$ 99,90.
    TEXT

    expect(article.chunks.count).to be >= 2
    expect(article.chunks.first.content).to start_with('Promessa de pagamento')

    found = KnowledgeChunk.where(account_id: account.id).search('quanto custa o plano de 500 mega?')
    expect(found.first.content).to include('R$ 99,90')
    expect(KnowledgeChunk.where(account_id: account.id).search('?!')).to be_empty
  end

  it 'checks a JSON content when saved' do
    article = account.knowledge_articles.new(title: 'Planos', content: '{"planos": [', content_format: 'json')

    expect(article).not_to be_valid
    article.content = '{"planos": []}'
    expect(article).to be_valid
  end

  it 'gives each agent the articles of no agent, of "todos" and of its own name' do
    everyone = account.knowledge_articles.create!(title: 'Empresa', content: 'Lojas e horários.')
    todos = account.knowledge_articles.create!(title: 'Financeiro', content: 'Vencimentos.', agents: ['Todos'])
    kaio = account.knowledge_articles.create!(title: 'Luzes da ONU', content: 'PON piscando.', agents: [' Kaio '])
    account.knowledge_articles.create!(title: 'Planos', content: 'Start 100.', agents: ['julia'])

    expect(kaio.agents).to eq(['kaio'])
    expect(account.knowledge_articles.for_agent('Kaio')).to contain_exactly(everyone, todos, kaio)
  end

  it 'finds an article by its keywords' do
    account.knowledge_articles.create!(title: 'Wi-Fi', content: 'Troque a senha pelo aplicativo.', keywords: 'ssid roteador')

    expect(KnowledgeChunk.where(account_id: account.id).search('ssid').first.content).to include('Troque a senha')
  end
end
