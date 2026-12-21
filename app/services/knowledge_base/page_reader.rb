# Reads a web page for the knowledge base: its title and visible text, by paragraphs, without
# menus, scripts and footers, and the pages it links to (for reading a whole site).
# Fetched through SafeFetch, which refuses private addresses.
class KnowledgeBase::PageReader
  MAX_BYTES = 3.megabytes
  NOISE = 'script, style, noscript, nav, header, footer, aside, form, svg, iframe'.freeze
  BLOCKS = 'h1, h2, h3, h4, h5, h6, p, li, td, th, dt, dd, blockquote, pre'.freeze

  class Error < StandardError; end

  pattr_initialize [:url!]

  # { title:, content:, links: }
  def perform
    document = Nokogiri::HTML(download)
    links = links_of(document)
    document.css(NOISE).each(&:remove)
    content = text_of(document)
    raise Error, I18n.t('knowledge_base.errors.empty_page') if content.blank?

    { title: title_of(document), content: content.first(KnowledgeArticle::MAX_CONTENT), links: links }
  end

  private

  # Absolute addresses, without the #part, of the links read before the menus are removed
  def links_of(document)
    document.css('a[href]').filter_map do |anchor|
      link = URI.join(url, anchor['href'].strip)
      link.fragment = nil
      link.to_s if link.is_a?(URI::HTTP)
    rescue URI::Error
      nil
    end.uniq
  end

  def text_of(document)
    body = document.at_css('main, article') || document.at_css('body') || document
    body.css(BLOCKS).map { |node| node.text.squish }.compact_blank.uniq.join("\n\n")
  end

  def title_of(document)
    document.at_css('title')&.text&.squish.presence || url
  end

  def download
    body = nil
    SafeFetch.fetch(url, validate_content_type: false, max_bytes: MAX_BYTES) { |result| body = result.tempfile.read }
    body.to_s.force_encoding(Encoding::UTF_8).scrub
  rescue SafeFetch::Error => e
    raise Error, I18n.t('knowledge_base.errors.page', error: e.message)
  end
end
