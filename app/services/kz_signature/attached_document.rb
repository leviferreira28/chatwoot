# A contract the agent attaches in the "Contratos" tab, already filled in: a PDF as it is, or a
# Word file (.docx) that kzsign turns into PDF. Up to MAX_BYTES; the kind comes from the file's
# first bytes (and .docx from its name), not from what the browser says.
class KzSignature::AttachedDocument
  MAX_BYTES = 10.megabytes
  ZIP_START = "PK\x03\x04".b

  def initialize(file)
    @file = file
  end

  def valid?
    @file.respond_to?(:read) && @file.size <= MAX_BYTES && (pdf_file? || docx_file?)
  end

  # The PDF to send (raises KzSignature::Client::Error when a Word file can't be converted)
  def pdf
    @pdf ||= docx_file? ? KzSignature::Client.new.render(data, {}) : data
  end

  private

  def data
    @data ||= begin
      @file.rewind if @file.respond_to?(:rewind)
      @file.read.to_s.b
    end
  end

  def pdf_file?
    data.start_with?('%PDF')
  end

  def docx_file?
    data.start_with?(ZIP_START) && @file.original_filename.to_s.downcase.end_with?('.docx')
  end
end
