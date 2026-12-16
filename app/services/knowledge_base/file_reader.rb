require 'zip'

# Reads the text of a file sent to the knowledge base: plain text (TXT, MD, CSV) or Word
# (DOCX, a zip whose word/document.xml holds the paragraphs). PDFs are read in the browser,
# which sends their text.
class KnowledgeBase::FileReader
  MAX_BYTES = 15.megabytes
  TEXT_EXTENSIONS = %w[.txt .md .csv].freeze
  WORD_NAMESPACE = { 'w' => 'http://schemas.openxmlformats.org/wordprocessingml/2006/main' }.freeze

  class Error < StandardError; end

  pattr_initialize [:file!]

  def perform
    raise Error, I18n.t('knowledge_base.errors.too_large') if file.size > MAX_BYTES

    text = docx? ? word_text : plain_text
    raise Error, I18n.t('knowledge_base.errors.empty_file') if text.blank?

    text.first(KnowledgeArticle::MAX_CONTENT)
  end

  private

  def extension
    File.extname(file.original_filename.to_s).downcase
  end

  def docx?
    extension == '.docx'
  end

  def plain_text
    raise Error, I18n.t('knowledge_base.errors.file_type') unless TEXT_EXTENSIONS.include?(extension)

    file.read.force_encoding(Encoding::UTF_8).scrub
  end

  def word_text
    xml = Zip::File.open(file.path) { |zip| zip.find_entry('word/document.xml')&.get_input_stream&.read }
    raise Error, I18n.t('knowledge_base.errors.file_type') if xml.nil?

    paragraphs = Nokogiri::XML(xml).xpath('//w:body//w:p', WORD_NAMESPACE)
    paragraphs.map { |paragraph| paragraph.xpath('.//w:t', WORD_NAMESPACE).map(&:text).join }.compact_blank.join("\n\n")
  rescue Zip::Error
    raise Error, I18n.t('knowledge_base.errors.file_type')
  end
end
