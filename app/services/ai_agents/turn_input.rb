# What one turn sends to the AI: the conversation so far (customer as "user", what was sent
# to the customer as "assistant") and, last, the customer messages not answered yet in the
# blocks the system block describes (# Mensagem do cliente, # [nome_contato], # Agente atual,
# # Data e Horário atual, # Contexto interno de handoff). Audio goes as its transcription,
# a location as its coordinates, images, PDFs and videos with what the media analysis saw
# in them (Inteligência artificial › Assistente e recursos), other files as a short note.
class AiAgents::TurnInput
  MEDIA_LABELS = { 'image' => '[imagem]', 'pdf' => '[documento PDF]', 'video' => '[vídeo]' }.freeze

  TIME_ZONE = 'America/Bahia'.freeze
  WEEKDAYS = %w[domingo segunda-feira terça-feira quarta-feira quinta-feira sexta-feira sábado].freeze

  pattr_initialize [:conversation!, :session!, :agent!]

  def pending
    @pending ||= incoming.where('messages.id > ?', session.last_answered_id).reorder(:id).to_a
  end

  # An audio still being transcribed: the turn waits a little for its text
  # An audio still being transcribed, or an image, PDF or video still being described
  def waiting_transcription?
    waiting_audio? || pending.any? do |message|
      message.attachments.any? { |file| MediaAnalysis::AnalyzeService.new(attachment: file).pending? }
    end
  end

  def messages
    history + [{ role: 'user', content: blocks }]
  end

  def blocks
    [
      "# Mensagem do cliente\n#{pending.map { |message| text_of(message) }.join("\n")}",
      "# [nome_contato]\n#{contact_name}",
      "# Agente atual\n#{agent.role}",
      "# Data e Horário atual\n#{self.class.now_text}",
      "# Contexto interno de handoff\n#{handoff.to_json}"
    ].join("\n\n")
  end

  # The conversation so far, without the customer messages not answered yet
  def transcript
    history
  end

  def contact_name
    AiAgents::ContactName.first_name(conversation.contact&.name).presence || 'cliente'
  end

  def self.now_text(time = Time.current)
    local = time.in_time_zone(TIME_ZONE)
    "#{WEEKDAYS[local.wday]}, #{local.strftime('%d/%m/%Y')} às #{local.strftime('%H:%M')}"
  end

  private

  def incoming
    conversation.messages.where(message_type: :incoming, private: false)
  end

  def history
    earlier = conversation.messages.where(private: false, message_type: %i[incoming outgoing])
    earlier = earlier.where('messages.id < ?', pending.first.id) if pending.any?
    earlier.reorder(id: :desc).limit(history_limit).to_a.reverse.filter_map do |message|
      content = text_of(message)
      { role: message.incoming? ? 'user' : 'assistant', content: content } if content.present?
    end
  end

  def waiting_audio?
    setting = conversation.account.transcription_setting
    return false if setting.nil?

    pending.any? do |message|
      setting.transcribes?(message) && message.attachments.any? { |file| file.audio? && file.meta&.dig('transcribed_text').blank? }
    end
  end

  def history_limit
    AgentToolSetting.for(conversation.account).number('historico_mensagens')
  end

  def handoff
    { reentrada: session.handoff.present? ? 1 : 0 }.merge(session.handoff.symbolize_keys.slice(:origem, :destino, :motivo, :resumo))
  end

  def text_of(message)
    ([message.content.to_s.strip] + message.attachments.map { |file| attachment_text(file) }).compact_blank.join("\n")
  end

  def attachment_text(file)
    return audio_text(file) if file.audio?
    return location_text(file) if file.location?
    return '[figurinha]' if file.file&.content_type == 'image/webp'

    media_text(file)
  end

  # Images, PDFs and videos go with what the media analysis saw in them
  def media_text(file)
    label = MEDIA_LABELS.fetch(MediaAnalysis::AnalyzeService.kind_of(file), "[#{file.file_type}]")
    description = file.meta&.dig('ai_description')
    description.present? ? "#{label} #{description}" : label
  end

  def audio_text(file)
    transcription = file.meta&.dig('transcribed_text')
    transcription.present? ? "[áudio] #{transcription}" : '[áudio sem transcrição]'
  end

  # The coordinates the location tools need, and the place name when WhatsApp sends one
  def location_text(file)
    place = file.fallback_title.present? ? " (#{file.fallback_title})" : ''
    "[localização] latitude: #{file.coordinates_lat}, longitude: #{file.coordinates_long}#{place}"
  end
end
