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
end
