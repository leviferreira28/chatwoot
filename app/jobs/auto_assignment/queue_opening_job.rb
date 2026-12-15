# Every minute: when a queue opens (a team's own hours, or an inbox's working hours), the
# conversations that waited are distributed right away instead of at the next periodic run
class AutoAssignment::QueueOpeningJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform(now = Time.current)
    inbox_ids = inboxes_of_teams_just_opened(now) + inboxes_just_opened(now)
    inbox_ids.uniq.each { |inbox_id| AutoAssignment::AssignmentJob.enqueue_for_inbox(inbox_id) }
  end

  private

  # Each team turns its own distribution on or off, so every inbox with a policy is checked
  def distributing_inboxes
    Inbox.joins(:assignment_policy)
  end

  def inboxes_of_teams_just_opened(now)
    account_ids = Team.where(business_hours_enabled: true).select { |team| team.open_at?(now) && team.closed_at?(now - 1.minute) }
                      .map(&:account_id)
    return [] if account_ids.empty?

    distributing_inboxes.where(account_id: account_ids).select(&:auto_assignment_v2_enabled?).map(&:id)
  end

  def inboxes_just_opened(now)
    distributing_inboxes.where(working_hours_enabled: true).includes(:working_hours).select do |inbox|
      inbox.auto_assignment_v2_enabled? && open_today?(inbox, now) && !open_today?(inbox, now - 1.minute)
    end.map(&:id)
  end

  def open_today?(inbox, time)
    local_time = time.in_time_zone(inbox.timezone)
    inbox.working_hours.find { |hours| hours.day_of_week == local_time.wday }&.open_at?(local_time)
  end
end
