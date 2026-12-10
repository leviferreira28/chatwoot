# Administrators use every inbox of the account; agents only the inboxes they belong to
class ConversationTools::InboxAccess
  pattr_initialize [:user!, :inbox!]

  def ensure!
    return if allowed?

    raise ConversationTools::Error, I18n.t('errors.conversation_tools.inbox_not_allowed')
  end

  private

  def allowed?
    account_user = inbox.account.account_users.find_by(user: user)
    return false if account_user.nil?

    account_user.administrator? || inbox.inbox_members.exists?(user: user)
  end
end
