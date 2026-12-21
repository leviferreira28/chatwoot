require 'rails_helper'
require 'zip'

RSpec.describe 'Knowledge base API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:base) { "/api/v1/accounts/#{account.id}/knowledge_articles" }

  it 'saves how the AI agents use an article' do
    article = account.knowledge_articles.create!(title: 'Planos', content: 'Start 100.')

    patch "#{base}/#{article.id}", params: { knowledge_article: { agent_mode: 'always', agents: %w[comercial], category: 'planos',
                                                                  priority: 60, active: false } },
                                   headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('agent_mode' => 'always', 'agents' => ['comercial'], 'priority' => 60, 'active' => false)
  end

  it 'imports the base exported from n8n' do
    file = Rack::Test::UploadedFile.new(StringIO.new([{ titulo: 'Wi-Fi', conteudo: 'Troque a senha.', agente: 'suporte' }].to_json),
                                        'application/json', original_filename: 'base.json')

    post "#{base}/import", params: { file: file }, headers: admin.create_new_auth_token

    expect(response.parsed_body).to eq('created' => 1, 'skipped' => 0)
  end

  it 'refuses a file that is not JSON' do
    file = Rack::Test::UploadedFile.new(StringIO.new('not json'), 'application/json', original_filename: 'base.json')

    post "#{base}/import", params: { file: file }, headers: admin.create_new_auth_token

    expect(response).to have_http_status(:unprocessable_entity)
  end

  it 'is only for administrators' do
    get base, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'saves a typed article and a PDF read by the browser' do
    post base, params: { knowledge_article: { title: 'Horário', content: 'Suporte das 8h às 22h.' } }, headers: admin.create_new_auth_token,
               as: :json
    post base, params: { source: 'file', file_name: 'planos.pdf', content: 'Plano 300 mega: R$ 79,90.' }, headers: admin.create_new_auth_token,
               as: :json

    expect(account.knowledge_articles.pluck(:title, :source)).to contain_exactly(%w[Horário text], %w[planos file])
  end

  it 'reads the paragraphs of a Word file' do
    docx = Tempfile.new(['manual', '.docx'])
    Zip::OutputStream.open(docx.path) do |zip|
      zip.put_next_entry('word/document.xml')
      zip.write('<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>' \
                '<w:p><w:r><w:t>Reinicie a ONU</w:t></w:r></w:p><w:p><w:r><w:t>Aguarde 2 minutos</w:t></w:r></w:p></w:body></w:document>')
    end

    post base, params: { source: 'file', file: Rack::Test::UploadedFile.new(docx.path, 'application/octet-stream') },
               headers: admin.create_new_auth_token

    expect(account.knowledge_articles.last.content).to eq("Reinicie a ONU\n\nAguarde 2 minutos")
  end

  it 'reads a web page' do
    reader = instance_double(KnowledgeBase::PageReader, perform: { title: 'Planos KzNet', content: 'Plano 1 giga' })
    allow(KnowledgeBase::PageReader).to receive(:new).with(url: 'https://kznet.com.br/planos').and_return(reader)

    post base, params: { source: 'url', url: 'https://kznet.com.br/planos' }, headers: admin.create_new_auth_token, as: :json

    expect(account.knowledge_articles.last.slice(:title, :source_url)).to eq('title' => 'Planos KzNet', 'source_url' => 'https://kznet.com.br/planos')
  end

  it 'keeps the mode chosen for a web page, as only for the assistant' do
    reader = instance_double(KnowledgeBase::PageReader, perform: { title: 'Wiki', content: 'Configuração', links: [] })
    allow(KnowledgeBase::PageReader).to receive(:new).and_return(reader)

    post base, params: { source: 'url', url: 'https://wiki.exemplo.com.br/', knowledge_article: { agent_mode: 'assistant' } },
               headers: admin.create_new_auth_token, as: :json

    expect(account.knowledge_articles.last.agent_mode).to eq('assistant')
  end

  it 'reads a whole site in the background' do
    post base, params: { source: 'site', url: 'https://wiki.exemplo.com.br/pt-br/modulos/', limit: 50,
                         knowledge_article: { agent_mode: 'assistant' } },
               headers: admin.create_new_auth_token, as: :json

    expect(response).to have_http_status(:accepted)
    expect(KnowledgeBase::SiteCrawlJob).to have_been_enqueued
      .with(account.id, 'https://wiki.exemplo.com.br/pt-br/modulos/', 50, { 'agent_mode' => 'assistant' })
  end

  it 'deletes the selected items at once, only from the account' do
    pages = %w[PIX Boleto].map { |title| account.knowledge_articles.create!(title: title, content: 'Configuração') }
    kept = account.knowledge_articles.create!(title: 'Planos', content: 'Start 100.')
    other = create(:account).knowledge_articles.create!(title: 'Outra conta', content: 'Texto')

    post "#{base}/bulk_delete", params: { ids: pages.map(&:id) + [other.id] }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['deleted']).to eq(2)
    expect(account.knowledge_articles.pluck(:id)).to eq([kept.id])
    expect(KnowledgeArticle.exists?(other.id)).to be(true)
  end
end
