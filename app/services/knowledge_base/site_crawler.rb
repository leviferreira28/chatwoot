# Reads a whole site into the knowledge base (Settings › Base de conhecimento, "Ler o site
# inteiro"): from the address given, it follows the links that stay in the same site and section
# (the address's folder), up to a number of pages. Each page becomes its own article, found
# again by its address on the next reading, so reading again updates the pages instead of
# copying them. The pages share the group "site:<address>", which says what to read again.
#
# A Wiki.js wiki (wiki.hubsoft.com.br) builds its menu in the browser, so its links alone don't
# reach every page: its public page list is read first, when the site has one.
class KnowledgeBase::SiteCrawler
  DEFAULT_PAGES = 100
  MAX_PAGES = 300
  GROUP_PREFIX = 'site:'.freeze
  NOT_PAGES = /\.(png|jpe?g|gif|svg|webp|ico|pdf|zip|rar|mp3|mp4|css|js|xml|json)\z/i
  WIKI_JS_LIST = '/graphql?query=%7Bpages%7Blist%7Bpath%20locale%7D%7D%7D'.freeze

  pattr_initialize [:account!, :start_url!, :limit!, :attributes!]

  def self.group_for(start_url)
    "#{GROUP_PREFIX}#{start_url}"
  end

  # { read:, skipped: }
  def perform
    queue = [start_url] + wiki_js_pages
    seen = Set.new
    result = { read: 0, skipped: 0 }
    while queue.any? && result[:read] < limit
      url = queue.shift
      next unless seen.add?(url) && in_scope?(url)

      page = read(url)
      if page
        result[:read] += 1
        queue.concat(page[:links])
      else
        result[:skipped] += 1
      end
    end
    result
  end

  private

  def read(url)
    page = KnowledgeBase::PageReader.new(url: url).perform
    save(url, page)
    page
  rescue KnowledgeBase::PageReader::Error, ActiveRecord::RecordInvalid
    nil
  end

  def save(url, page)
    article = account.knowledge_articles.find_or_initialize_by(source_url: url)
    article.update!(attributes.merge('title' => page[:title].first(200), 'content' => page[:content], 'source' => 'url',
                                     'group_name' => self.class.group_for(start_url)))
  end

  def in_scope?(url)
    uri = URI.parse(url)
    uri.host == start_uri.host && uri.path.to_s.start_with?(section) && !uri.path.to_s.match?(NOT_PAGES)
  rescue URI::Error
    false
  end

  def start_uri
    @start_uri ||= URI.parse(start_url)
  end

  # The folder of the address given: "/pt-br/modulos/" for ".../pt-br/modulos/" or ".../pt-br/modulos/inicio"
  def section
    @section ||= start_uri.path.to_s.sub(%r{[^/]*\z}, '').presence || '/'
  end

  def wiki_js_pages
    body = nil
    SafeFetch.fetch("#{start_uri.scheme}://#{start_uri.host}#{WIKI_JS_LIST}", validate_content_type: false) do |result|
      body = result.tempfile.read
    end
    Array(JSON.parse(body.to_s).dig('data', 'pages', 'list')).map do |page|
      "#{start_uri.scheme}://#{start_uri.host}/#{page['locale']}/#{page['path']}"
    end
  rescue SafeFetch::Error, JSON::ParserError
    []
  end
end
