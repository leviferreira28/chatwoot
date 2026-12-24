# The client's data written in a contract PDF (HubSoft's terms have it in the client's
# identification): the name after "Nome / Razão social", "Nome do cliente" or "Nome completo",
# letters only and on the label's line, and the CPF or CNPJ that comes after that name (so a
# representative's or the company's written before it is not taken). kzsign reads the text of
# the first pages; a PDF it can't read gives no data.
class KzSignature::ContractText
  NAME_LABEL = %r{^[^\S\n]*(?:nome\s*/\s*raz[ãa]o\s+social|nome\s+do\s+cliente|nome\s+completo)[^\S\n]*:?[^\S\n]*
                 (\p{L}[\p{L}\ '.-]{2,119}?)(?=[^\S\n]*CPF\b|[^\S\n]*$)}ix
  CPF_PATTERN = %r{CPF\D{0,30}(\d{2}\.?\d{3}\.?\d{3}/?\d{4}-?\d{2}|\d{3}\.?\d{3}\.?\d{3}-?\d{2})(?!\d)}

  def initialize(pdf)
    @pdf = pdf
  end

  def name
    client_data.to_a[1].to_s.strip
  end

  # None without the client's name, to not take someone else's
  def cpf
    client_data&.post_match.to_s[CPF_PATTERN, 1].to_s
  end

  private

  def client_data
    return @client_data if defined?(@client_data)

    @client_data = text.match(NAME_LABEL)
  end

  def text
    KzSignature::Client.new.page_text(@pdf)
  rescue KzSignature::Client::Error
    ''
  end
end
