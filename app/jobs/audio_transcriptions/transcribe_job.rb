class AudioTranscriptions::TranscribeJob < ApplicationJob
  queue_as :low

  # Some channels save the attachment before its file is uploaded
  retry_on ActiveStorage::FileNotFoundError, wait: 5.seconds, attempts: 3
  retry_on AudioTranscriptions::GroqClient::Error, wait: 30.seconds, attempts: 2 do |job, error|
    Rails.logger.warn("[AudioTranscription] failed for attachment #{job.arguments.first}: #{error.message}")
  end

  def perform(attachment_id)
    attachment = Attachment.find_by(id: attachment_id)
    return if attachment.blank?

    AudioTranscriptions::TranscribeService.new(attachment: attachment).perform
  end
end
