# Tells the people of a conversation that its customer signed a contract (KzSign or ZapSign):
# the conversation's agent or, without one, its team, or the account's administrators. Each
# gets a notification (the bell), which the dashboard also shows as a short pop-up and as a
# green dot on the conversation's Contratos tab.
class Contracts::SignedNotifier
  pattr_initialize :conversation, :contract_name, :signer_name

  def perform
    meta = { 'contract' => contract_name, 'signer' => signer_name.presence || conversation.contact&.name }
    recipients.each do |user|
      NotificationBuilder.new(notification_type: 'contract_signed', user: user, account: conversation.account,
                              primary_actor: conversation, meta: meta).perform
    end
  end

  private

  def recipients
    return [conversation.assignee] if conversation.assignee
    return conversation.team.members.to_a if conversation.team&.members&.exists?

    conversation.account.administrators.to_a
  end
end
