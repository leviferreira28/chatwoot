# Describes a customer's image, PDF or video in the background (MediaAnalysis::AnalyzeService).
# The AI agents wait for it before answering, so it doesn't go to the low queue.
class MediaAnalysis::AnalyzeJob < ApplicationJob
  queue_as :default

  # Some channels save the attachment before its file is uploaded
  retry_on ActiveStorage::FileNotFoundError, wait: 5.seconds, attempts: 3
  retry_on MediaAnalysis::GeminiClient::Error, MediaAnalysis::OpenaiClient::Error, wait: 15.seconds, attempts: 2 do |job, error|
    Rails.logger.warn("[MediaAnalysis] failed for attachment #{job.arguments.first}: #{error.message}")
  end

  def perform(attachment_id)
    attachment = Attachment.find_by(id: attachment_id)
    return if attachment.blank?

    MediaAnalysis::AnalyzeService.new(attachment: attachment).perform
  end
end
