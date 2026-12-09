# Sends the team's out-of-office message when a conversation is moved to a team that
# is closed, e.g. when the bot hands the customer over at night.
class TeamBusinessHoursListener < BaseListener
  def team_changed(event)
    conversation = extract_conversation_and_account(event)[0]
    Teams::OutOfOfficeMessageService.new(conversation: conversation).perform
  end
end
