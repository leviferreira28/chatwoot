require 'rails_helper'
require 'zip'

RSpec.describe 'Knowledge base API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:base) { "/api/v1/accounts/#{account.id}/knowledge_articles" }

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
end
