# Transcribes an audio attachment when the account turned transcription on for that
# side of the conversation (customer or agent) and shows the text under the audio.
class AudioTranscriptions::TranscribeService
  pattr_initialize [:attachment!]

  LOG_TAG = '[AudioTranscription]'.freeze

  def perform
    reason = skip_reason
    return log("attachment #{attachment.id} skipped: #{reason}") if reason

    text = attachment.file.blob.open { |file| client.transcribe(file) }
    return log("attachment #{attachment.id}: GroqCloud returned no text") if text.blank?

    attachment.update!(meta: (attachment.meta || {}).merge('transcribed_text' => text))
    message.reload.send_update_event
    log("attachment #{attachment.id}: transcribed #{text.length} characters")
  end

  private

  # Why this audio is not transcribed, logged so a missing transcription can be explained
  def skip_reason
    return 'no message or transcription setting' if message.blank? || setting.blank?
    return 'file not attached' unless attachment.file.attached?
    return 'already transcribed' if attachment.meta&.[]('transcribed_text').present?
    return 'file larger than 25 MB' if attachment.file.blob.byte_size > AudioTranscriptions::GroqClient::MAX_FILE_SIZE

    "turned off for #{message.incoming? ? 'customer' : 'agent'} audios" unless setting.transcribes?(message)
  end

  def log(text)
    Rails.logger.info("#{LOG_TAG} #{text}")
  end

  def client
    AudioTranscriptions::GroqClient.new(setting: setting)
  end

  def message
    attachment.message
  end

  def setting
    @setting ||= message&.account&.transcription_setting
  end
end
