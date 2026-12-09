# Sends internal chat events to the dashboards of everyone in a room.
class InternalChat::Broadcaster
  MESSAGE_CREATED = 'internal_chat.message.created'.freeze
  ROOM_UPDATED = 'internal_chat.room.updated'.freeze
  TYPING = 'internal_chat.typing'.freeze

  pattr_initialize [:room!]

  def message_created(message)
    broadcast(MESSAGE_CREATED, message.push_event_data)
  end

  def room_updated
    broadcast(ROOM_UPDATED, { room_id: room.id })
  end

  def typing(user, is_typing)
    broadcast(TYPING, { room_id: room.id, user: { id: user.id, name: user.available_name }, typing: is_typing }, except: user)
  end

  private

  def broadcast(event_name, data, except: nil)
    recipients = room.audience
    recipients = recipients.where.not(id: except.id) if except
    tokens = recipients.pluck(:pubsub_token).compact
    return if tokens.empty?

    ActionCableBroadcastJob.perform_later(tokens, event_name, data.merge(account_id: room.account_id))
  end
end
