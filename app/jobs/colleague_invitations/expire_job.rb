# Every minute: invitations into a conversation not answered in time are cancelled by
# themselves, noted in the conversation and told to both agents
class ColleagueInvitations::ExpireJob < ApplicationJob
  queue_as :scheduled_jobs

  BATCH_SIZE = 200

  def perform
    ColleagueInvitation.past_due.includes(:account, :conversation, :inviter, :invitee).limit(BATCH_SIZE).each(&:expire!)
  end
end
