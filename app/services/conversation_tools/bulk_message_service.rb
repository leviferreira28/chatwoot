# One message to many conversations in progress (status open), chosen by filters: whose
# they are or a folder ("Minhas pastas"), team, channel, pending return and on hold. Agents
# reach only their own conversations; a folder reaches its conversations the user can see.
# Or the conversations selected in the list (filters[:ids], display ids), among those the
# user can see. Conversations whose WhatsApp window is closed are left out, since only a
# template could reach them. The messages go out spaced, so the numbers are not flagged as spam.
class ConversationTools::BulkMessageService
  MAX_CONVERSATIONS = 300
  SPACING = 3.seconds
  HOLD_OPTIONS = %w[include only exclude].freeze

  pattr_initialize [:account!, :user!, :filters!]

  # How many would receive it and how many are outside the window
  def preview
    reachable, unreachable = conversations.partition(&:can_reply?)
    { total: reachable.size + unreachable.size, reachable: reachable.size, outside_window: unreachable.size, limit: MAX_CONVERSATIONS }
  end

  def perform(content)
    reachable = conversations.select(&:can_reply?)
    reachable.each_with_index do |conversation, index|
      ConversationTools::BulkMessageJob.set(wait: index * SPACING).perform_later(conversation.id, user.id, content)
    end
    reachable.size
  end

  private

  def conversations
    @conversations ||= scope.includes(:inbox, :contact).order(:id).limit(MAX_CONVERSATIONS).to_a
  end

  def scope
    return selected_scope if filters[:ids].present?

    relation = base_scope.where(filters.to_h.symbolize_keys.slice(:team_id, :inbox_id).compact_blank)
                         .where.not(inbox_id: account.inboxes.inactive.select(:id))
    relation = relation.where(flag(ConversationCallback::CALLBACK_KEY)) if ActiveModel::Type::Boolean.new.cast(filters[:callback])
    hold_filter(relation)
  end

  # A folder's conversations, otherwise whose they are
  def base_scope
    return folder_scope if filters[:folder_id].present?

    relation = account.conversations.open
    assignee_filter == :all ? relation : relation.where(assignee_id: assignee_filter)
  end

  def folder_scope
    folder = ConversationFolder.visible_to(user).where(account_id: account.id).find(filters[:folder_id])
    relation = account.conversations.open.where(id: folder.items.select(:conversation_id))
    Conversations::PermissionFilterService.new(relation, user, account).perform
  end

  def selected_scope
    relation = account.conversations.open.where(display_id: Array(filters[:ids])).where.not(inbox_id: account.inboxes.inactive.select(:id))
    Conversations::PermissionFilterService.new(relation, user, account).perform
  end

  def administrator?
    account.account_users.find_by!(user_id: user.id).administrator?
  end

  def assignee_filter
    return user.id unless administrator?

    case filters[:assignee].to_s
    when '', 'me' then user.id
    when 'all' then :all
    else account.users.find(filters[:assignee]).id
    end
  end

  def hold_filter(relation)
    case HOLD_OPTIONS.include?(filters[:hold].to_s) ? filters[:hold].to_s : 'include'
    when 'only' then relation.where(flag(ConversationHold::HOLD_KEY))
    when 'exclude' then relation.not_on_hold
    else relation
    end
  end

  def flag(key)
    Arel::Nodes::NamedFunction.new('jsonb_exists', [Conversation.arel_table[:additional_attributes], Arel::Nodes.build_quoted(key)])
  end
end
