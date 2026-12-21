# Reads a whole site into the knowledge base in the background (KnowledgeBase::SiteCrawler)
class KnowledgeBase::SiteCrawlJob < ApplicationJob
  queue_as :low

  def perform(account_id, start_url, limit, attributes)
    account = Account.find(account_id)
    result = KnowledgeBase::SiteCrawler.new(account: account, start_url: start_url, limit: limit, attributes: attributes).perform
    Rails.logger.info("[knowledge_base] site #{start_url}: #{result[:read]} pages read, #{result[:skipped]} skipped")
  end
end
