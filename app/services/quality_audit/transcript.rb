# The conversation as the auditor reads it for one attendant: each line labelled (CLIENTE, IA,
# the audited attendant, other attendants, notes and events), personal data masked before
# anything goes to the AI, and the support data on the attendant's audios.
class QualityAudit::Transcript
  MAX_LENGTH = 60_000
  AUDIO_LIMIT_PERCENT = 40
  MASKS = [
    [%r{\b\d{2}\.?\d{3}\.?\d{3}/?\d{4}-?\d{2}\b}, '[CNPJ]'],
    [/\b\d{3}\.?\d{3}\.?\d{3}[-.]?\d{2}\b/, '[CPF]'],
    [/[\w.+-]+@[\w-]+\.[\w.-]+/, '[EMAIL]'],
    [/(LOGIN|SENHA|USU[ÁA]RIO)([^:\n]*):\s*\S+/i, '\1\2: [OCULTO]'],
    [/\b(login|senha)\s+é\s+\S+/i, '\1 é [OCULTO]']
  ].freeze
  MEDIA = { 'image' => '[imagem]', 'video' => '[vídeo]', 'file' => '[documento]', 'location' => '[localização]' }.freeze
  # "*Ana*:" or "*Ana:*" the signature puts before an attendant's message
  SIGNATURE = /\A\*[^*\n]+(?::\*|\*:)\s*/

  pattr_initialize [:conversation!, :user!]

  def text
    header = "Atendimento: #{conversation.display_id}\nAtendente auditado: #{user.name}\n" \
             "Avalie SOMENTE as linhas do atendente auditado. CLIENTE, IA e outros atendentes são contexto.\n\n"
    "#{header}#{body}\n\n#{support_data}"
  end

  def audio_limited?
    audio_percent >= AUDIO_LIMIT_PERCENT
  end

  private

  def lines
    @lines ||= conversation.messages.includes(:attachments, :sender).reorder(:created_at, :id).filter_map { |message| line(message) }
  end

  # Long conversations keep their end, where the attendant usually is
  def body
    joined = lines.map { |entry| "[#{time(entry[:at])}] #{entry[:label]}: #{entry[:text]}" }.join("\n")
    joined.length > MAX_LENGTH ? "[…início da conversa omitido…]\n#{joined.last(MAX_LENGTH)}" : joined
  end

  def line(message)
    label = label_of(message)
    text = content_of(message, attendant: message.sender_type == 'User')
    return if label.nil? || text.blank?

    { label: label, text: text, at: message.created_at, own: message.sender_type == 'User' && message.sender_id == user.id,
      audio: audio_without_text?(message), note: message.private? }
  end

  def label_of(message)
    return 'EVENTO' if message.activity?
    return 'CLIENTE' if message.incoming?
    return if message.template?
    return (message.private? ? nil : 'IA (agente de IA, não auditar)') if ai_message?(message)
    return unless message.sender_type == 'User'

    attendant_label(message)
  end

  # The KzChat AI agents write without a sender; bots are senders of their own
  def ai_message?(message)
    message.content_attributes['ai_agent'].present? || Message::BOT_SENDER_TYPES.include?(message.sender_type)
  end

  def attendant_label(message)
    base = message.private? ? 'NOTA INTERNA' : 'ATENDENTE'
    message.sender_id == user.id ? "#{base} AUDITADO (#{user.name})" : "#{base} de #{message.sender&.name} (não auditado)"
  end

  def content_of(message, attendant:)
    parts = message.attachments.map { |attachment| media_text(attachment, attendant) }
    text = message.content.to_s.sub(SIGNATURE, '').strip
    parts << mask(text) if text.present?
    parts.compact_blank.join(' ')
  end

  def media_text(attachment, attendant)
    return MEDIA.fetch(attachment.file_type, attendant ? '[arquivo enviado]' : '[documento]') unless attachment.audio?

    transcribed = attachment.meta&.dig('transcribed_text').presence
    return "[áudio transcrito] #{mask(transcribed)}" if transcribed

    attendant ? '[ÁUDIO sem transcrição]' : '[áudio]'
  end

  def audio_without_text?(message)
    message.attachments.any? { |attachment| attachment.audio? && attachment.meta&.dig('transcribed_text').blank? }
  end

  def mask(text)
    MASKS.reduce(text) { |masked, (pattern, replacement)| masked.gsub(pattern, replacement) }
  end

  def own_replies
    lines.select { |entry| entry[:own] && !entry[:note] }
  end

  def audio_percent
    replies = own_replies
    replies.empty? ? 0 : (replies.count { |entry| entry[:audio] } * 100.0 / replies.size).round
  end

  def support_data
    audios = own_replies.count { |entry| entry[:audio] }
    "--- DADOS DE APOIO (não fazem parte da conversa) ---\n" \
      "Respostas do atendente auditado: #{own_replies.size}\n" \
      "Áudios do atendente auditado sem transcrição: #{audios} (#{audio_percent}% das respostas)\n" \
      "Avaliação limitada por áudio: #{audio_limited? ? 'SIM' : 'NÃO'}"
  end

  def time(at)
    at.in_time_zone(QualityAudit::Period::TIME_ZONE).strftime('%d/%m %H:%M')
  end
end
