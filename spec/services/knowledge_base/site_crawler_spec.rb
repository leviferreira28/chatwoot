require 'rails_helper'

RSpec.describe KnowledgeBase::SiteCrawler do
  let(:account) { create(:account) }
  let(:start) { 'https://wiki.exemplo.com.br/pt-br/modulos/' }
  let(:pages) do
    {
      start => { title: 'Módulos', content: 'Índice',
                 links: ["#{start}pix", "#{start}boleto", 'https://wiki.exemplo.com.br/pt-br/atualizacoes/v1'] },
      "#{start}pix" => { title: 'PIX', content: 'Como configurar o PIX', links: [start] },
      "#{start}boleto" => { title: 'Boleto', content: 'Como configurar o boleto', links: [] }
    }
  end

  def crawl(limit: 10)
    described_class.new(account: account, start_url: start, limit: limit, attributes: { 'agent_mode' => 'assistant' }).perform
  end

  before do
    allow(SafeFetch).to receive(:fetch).and_raise(SafeFetch::Error, 'sem lista')
    allow(KnowledgeBase::PageReader).to receive(:new) do |url:|
      instance_double(KnowledgeBase::PageReader, perform: pages.fetch(url))
    end
  end

  it 'reads the pages of the section, each as an item only for the assistant' do
    expect(crawl).to eq(read: 3, skipped: 0)
    expect(account.knowledge_articles.pluck(:title)).to contain_exactly('Módulos', 'PIX', 'Boleto')
    expect(account.knowledge_articles.pluck(:agent_mode).uniq).to eq(['assistant'])
  end

  it 'updates the same items when read again, up to the page limit' do
    crawl
    crawl(limit: 2)

    expect(account.knowledge_articles.count).to eq(3)
    expect(account.knowledge_articles.pluck(:group_name).uniq).to eq(["site:#{start}"])
  end
end
