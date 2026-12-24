# The identity check by AI of a contract whose model has "Verificar com IA" on: once the
# customer sent the document (and the selfie, when asked), the AI credential picked in
# Integração › KzSign looks at them and says whether the face is the document's, whether the
# name (and the CPF, when the contract has one) match, and whether the document looks
# genuine. It only warns: the result goes to the team as a private note in the conversation
# and is kept on the contract, never in the signed PDF, and never stops the signature.
class KzSignature::IdentityCheck
  WAIT = 20.seconds
  RESULTS = %w[match attention mismatch].freeze
  # The AI's words for each result
  ANSWERS = { 'confere' => 'match', 'atencao' => 'attention', 'nao_confere' => 'mismatch' }.freeze
  # Each check the AI answers, as the note lists it (face, name, CPF, document)
  CHECKS = { 'face' => 'rosto', 'name' => 'nome', 'cpf' => 'cpf', 'document' => 'documento' }.freeze
  # The client's name in a contract (HubSoft's terms: "Nome / Razão social", "Nome do CLIENTE"): letters
  # only, on the label's line, up to the line's end or a "CPF" written beside it
  NAME_LABEL = %r{^[^\S\n]*(?:nome\s*/\s*raz[ãa]o\s+social|nome\s+do\s+cliente|nome\s+completo)[^\S\n]*:?[^\S\n]*
                 (\p{L}[\p{L}\ '.-]{2,119}?)(?=[^\S\n]*CPF\b|[^\S\n]*$)}ix
  CPF_PATTERN = %r{CPF\D{0,30}(\d{2}\.?\d{3}\.?\d{3}/?\d{4}-?\d{2}|\d{3}\.?\d{3}\.?\d{3}-?\d{2})(?!\d)}
  SYSTEM = <<~PROMPT.freeze
    Você confere a identidade de quem assina um contrato, olhando as imagens enviadas por ele.
    Responda só com um JSON, sem nenhum texto fora dele, neste formato:
    {"rosto": "confere|nao_confere|inconclusivo|sem_selfie", "nome": "confere|nao_confere|ilegivel",
     "cpf": "confere|nao_confere|ilegivel|sem_cpf", "documento": "parece_original|suspeito",
     "resultado": "confere|atencao|nao_confere", "motivo": "uma frase curta em português"}
    Regras:
    - rosto: a pessoa da selfie é a mesma da foto do documento.
    - nome e cpf: comparados com os dados do contrato; diferenças só de acento, maiúsculas ou abreviação não contam.
      O nome do signatário (digitado no envio) pode ser só parte do nome completo; quando houver o nome escrito no
      contrato, compare o documento principalmente com ele, e aponte se o nome escrito no contrato for de outra pessoa.
    - Sem CPF informado, use "sem_cpf": a falta do CPF não é motivo de "atencao" nem aparece no motivo.
    - documento suspeito: foto de tela, montagem, recorte, documento de outra pessoa ou imagem que não é documento.
    - resultado "confere" só quando tudo o que deu para conferir bate e o documento parece original;
      "nao_confere" quando o rosto, o nome ou o CPF claramente não batem; nos outros casos, "atencao".
    - No motivo, não escreva números de documento nem dados além do necessário.
  PROMPT

  pattr_initialize :request

  def perform
    return unless due?

    I18n.with_locale(request.account.locale) do
      result = check
      request.update!(identity_check: result.merge('photos' => fingerprint, 'at' => Time.current.iso8601))
      KzSignature::IdentityCheckNote.new(request, result).perform
    end
  end

  private

  def due?
    request.settings['ai_check'] && setting&.ai_credential && photos.complete? && request.document_front.attached? &&
      request.identity_check['photos'] != fingerprint
  end

  def check
    answer = KzSignature::IdentityCheckCompletion.new(credential: setting.ai_credential, model: setting.identity_model,
                                                      system: SYSTEM, prompt: prompt, images: images).perform
    parse(answer)
  rescue Credentials::ChatCompletion::Error, KzSignature::Client::Error => e
    { 'result' => 'unchecked', 'reason' => e.message.to_s.first(200) }
  end

  def parse(answer)
    data = JSON.parse(answer.to_s[/\{.*\}/m].to_s)
    result = ANSWERS[data['resultado'].to_s]
    return { 'result' => 'unchecked', 'reason' => I18n.t('kz_signature.identity_check.unreadable') } unless result

    { 'result' => result, 'reason' => data['motivo'].to_s.first(300), 'checks' => checks(data) }
  rescue JSON::ParserError
    { 'result' => 'unchecked', 'reason' => I18n.t('kz_signature.identity_check.unreadable') }
  end

  # { 'face' => 'confere', ... } with the AI's word for each check it answered
  def checks(data)
    CHECKS.transform_values { |key| data[key].to_s.first(20) }.compact_blank
  end

  def prompt
    lines = ["Nome do signatário (informado no envio): #{request.signer_name}"]
    lines << "Nome escrito no contrato: #{written_name}" if written_name.present?
    lines << "CPF no contrato: #{cpf}" if cpf.present?
    lines << "Documento informado: #{request.document_type.presence || 'não informado'}"
    lines << "Imagens, nesta ordem: #{images.pluck(:label).join(', ')}."
    lines.join("\n")
  end

  # The CPF of the contract's variables, or else the one written in the contract (a PDF from
  # HubSoft has it in the client's identification), or the one saved on the conversation or the
  # contact (as HubSoft's lookup reads it), when there is one
  def cpf
    @cpf ||= contract_cpf.presence || written_cpf.presence || saved_cpf.to_s
  end

  # The client's CPF or CNPJ written in the contract: the first one after the client's name, so a
  # representative's or a company's CPF written before it is not taken. None without the name.
  def written_cpf
    client_data&.post_match.to_s[CPF_PATTERN, 1]
  end

  # The client's name written in the contract's first pages, when it has one of the labels
  def written_name
    client_data.to_a[1].to_s.strip
  end

  def client_data
    return @client_data if defined?(@client_data)

    @client_data = contract_text.match(NAME_LABEL)
  end

  # The text of the contract's first pages (read once by kzsign); empty when it can't be read
  def contract_text
    @contract_text ||= KzSignature::Client.new.page_text(request.original_pdf.download)
  rescue KzSignature::Client::Error
    @contract_text = ''
  end

  def contract_cpf
    Array(request.answers).find { |answer| answer['variable'].to_s.downcase.include?('cpf') }&.dig('value').to_s
  end

  def saved_cpf
    [request.conversation&.custom_attributes, request.contact&.custom_attributes].compact.each do |attributes|
      value = Hubsoft::CustomerLookupService::DOCUMENT_ATTRIBUTES.lazy.map { |key| attributes[key] }.find(&:present?)
      return value if value.present?
    end
    nil
  end

  # { label:, mime_type:, data: } of each photo; a PDF document by its first page
  def images
    @images ||= photos.taken.map do |kind|
      { label: I18n.t("kz_signature.audit.photo_#{kind}") }.merge(picture(request.public_send(kind).blob))
    end
  end

  def picture(blob)
    return { mime_type: 'image/png', data: KzSignature::Client.new.page_image(blob.download) } if blob.content_type == 'application/pdf'

    { mime_type: blob.content_type, data: blob.download }
  end

  def fingerprint
    @fingerprint ||= photos.taken.map { |kind| request.public_send(kind).blob.checksum }.join(',')
  end

  def photos
    @photos ||= KzSignature::Photos.new(request)
  end

  def setting
    @setting ||= request.account.kz_signature_setting
  end
end
