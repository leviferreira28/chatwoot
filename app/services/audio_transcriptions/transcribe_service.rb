# Transcribes an audio attachment when the account turned transcription on for that
# side of the conversation (customer or agent) and shows the text under the audio.
class AudioTranscriptions::TranscribeService
  pattr_initialize [:attachment!]

  def perform
    return unless transcribable?

    text = attachment.file.blob.open { |file| client.transcribe(file) }
    return if text.blank?

    attachment.update!(meta: (attachment.meta || {}).merge('transcribed_text' => text))
    message.reload.send_update_event
  end

  private

  def transcribable?
    return false if message.blank? || setting.blank? || !attachment.file.attached?
    return false if attachment.meta&.[]('transcribed_text').present?
    return false if attachment.file.blob.byte_size > AudioTranscriptions::GroqClient::MAX_FILE_SIZE

    setting.transcribes?(message)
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
