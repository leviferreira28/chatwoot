# Every 10 minutes: asks Meta the status of the templates created in KzChat that are still in
# review. When Meta decides, it updates the list of templates and warns whoever created it in the
# dashboard (approved, or rejected with Meta's reason).
class Whatsapp::TemplateStatusPollJob < ApplicationJob
  queue_as :scheduled_jobs

  BATCH_SIZE = 50
  CHECK_EVERY = 5.minutes
  EVENT = 'template.status_changed'.freeze

  def perform
    pending = TemplateSubmission.pending
    due = pending.where(status_checked_at: nil).or(pending.where(status_checked_at: ...CHECK_EVERY.ago))
    due.includes(:user, inbox: :channel).limit(BATCH_SIZE).each { |submission| check(submission) }
  end

  private

  def check(submission)
    channel = submission.inbox&.channel
    return submission.destroy if channel.blank?

    template = Whatsapp::Templates::Manager.new(channel: channel).status(submission.name, submission.language)
    submission.update!(status_checked_at: Time.current)
    return if template.blank? || template['status'] == submission.status

    submission.update!(status: template['status'], category: template['category'].presence || submission.category,
                       rejected_reason: template['rejected_reason'].presence)
    Whatsapp::Templates::Manager.new(channel: channel).sync
    warn_creator(submission)
  end

  def warn_creator(submission)
    return if submission.user.blank?

    ActionCableBroadcastJob.perform_later([submission.user.pubsub_token], EVENT,
                                          submission.push_data.merge(account_id: submission.account_id))
  end
end
