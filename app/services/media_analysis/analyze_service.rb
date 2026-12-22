# Describes a file the customer sent (image, PDF or video) when the account turned media
# analysis on (Inteligência artificial › Assistente e recursos), with the instructions the n8n flows used. The text is kept in
# the attachment (meta "ai_description"): the conversation shows it under the file and the AI
# agents read it in place of the file.
class MediaAnalysis::AnalyzeService
  LOG_TAG = '[MediaAnalysis]'.freeze
  MAX_TEXT = 4000
  # The n8n instructions, one per kind of file
  PROMPTS = YAML.load_file(Rails.root.join('config/media_analysis_prompts.yml')).freeze

  pattr_initialize [:attachment!]

  def self.kind_of(attachment)
    return 'image' if attachment.image?
    return 'video' if attachment.video?

    'pdf' if attachment.file? && attachment.file.attached? && attachment.file.content_type == 'application/pdf'
  end

  # Right after the file is saved, when the account analyses media
  def self.enqueue(attachment)
    return unless attachment.image? || attachment.video? || attachment.file?
    return unless attachment.account&.ai_feature_settings&.exists?(feature: AiFeatureSetting::MEDIA_FEATURE)

    MediaAnalysis::AnalyzeJob.perform_later(attachment.id)
  end

  def perform
    return unless pending?

    text = attachment.file.blob.open { |file| describe(file.read) }
    return log("attachment #{attachment.id}: no text") if text.blank?

    save(kind == 'pdf' ? MediaAnalysis::PdfSummary.new(text).to_s : text)
  end

  # A customer file the account analyses that has no description yet
  def pending?
    analysed_kind? && fits? && readable? && attachment.meta&.dig('ai_description').blank?
  end

  private

  def analysed_kind?
    (attachment.message&.incoming? && kind.present? && setting&.media_types&.include?(kind)) || false
  end

  def fits?
    attachment.file.attached? && attachment.file.blob.byte_size <= MediaAnalysis::GeminiClient::MAX_FILE_SIZE
  end

  def kind
    @kind ||= self.class.kind_of(attachment)
  end

  # A video needs Gemini (main or reserve); images and PDFs are read by both
  def readable?
    setting.attempts.any? { |credential, _model| reads?(credential) }
  end

  def reads?(credential)
    AiFeatureSetting::MEDIA_READS.fetch(credential.provider, []).include?(kind)
  end

  def setting
    @setting ||= attachment.message&.account&.ai_feature_settings&.find_by(feature: AiFeatureSetting::MEDIA_FEATURE)
  end

  # The main credential first; the reserve when it fails. The last failure goes to the job's retries.
  def describe(data)
    errors = [MediaAnalysis::GeminiClient::Error, MediaAnalysis::OpenaiClient::Error]
    setting.with_reserve(*errors, usable: method(:reads?)) do |credential, model|
      client_for(credential).new(credential: credential, model: model).describe(data, attachment.file.content_type, PROMPTS.fetch(kind))
    end
  end

  def client_for(credential)
    credential.provider == 'openai' ? MediaAnalysis::OpenaiClient : MediaAnalysis::GeminiClient
  end

  def save(text)
    attachment.update!(meta: (attachment.meta || {}).merge('ai_description' => text.strip.first(MAX_TEXT)))
    attachment.message.reload.send_update_event
    log("attachment #{attachment.id}: #{kind} described in #{text.length} characters")
  end

  def log(text)
    Rails.logger.info("#{LOG_TAG} #{text}")
  end
end
