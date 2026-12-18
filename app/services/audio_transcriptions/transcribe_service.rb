# Transcribes an audio attachment when the account turned transcription on for that
# side of the conversation (customer or agent) and shows the text under the audio.
class AudioTranscriptions::TranscribeService
  pattr_initialize [:attachment!]

  LOG_TAG = '[AudioTranscription]'.freeze

  def perform
    reason = skip_reason
    return log("attachment #{attachment.id} skipped: #{reason}") if reason

    text = attachment.file.blob.open { |file| setting.client.transcribe(file) }
    return log("attachment #{attachment.id}: #{setting.provider} returned no text") if text.blank?

    save_transcription(text)
  end

  private

  # Why this audio is not transcribed, logged so a missing transcription can be explained
  def skip_reason
    return 'no message or transcription setting' if message.blank? || setting.blank?

    file_skip_reason || turned_off_reason
  end

  def file_skip_reason
    return 'file not attached' unless attachment.file.attached?
    return 'already transcribed' if attachment.meta&.[]('transcribed_text').present?

    max_size = setting.client.class::MAX_FILE_SIZE
    "file larger than #{max_size / 1.megabyte} MB" if attachment.file.blob.byte_size > max_size
  end

  def turned_off_reason
    "turned off for #{message.incoming? ? 'customer' : 'agent'} audios" unless setting.transcribes?(message)
  end

  def save_transcription(text)
    attachment.update!(meta: (attachment.meta || {}).merge('transcribed_text' => text))
    message.reload.send_update_event
    log("attachment #{attachment.id}: transcribed #{text.length} characters")
  end

  def log(text)
    Rails.logger.info("#{LOG_TAG} #{text}")
  end

  def message
    attachment.message
  end

  def setting
    @setting ||= message&.account&.transcription_setting
  end
end
