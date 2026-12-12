# Sends internal chat events to the dashboards of everyone in a room.
class InternalChat::Broadcaster
  MESSAGE_CREATED = 'internal_chat.message.created'.freeze
  ROOM_UPDATED = 'internal_chat.room.updated'.freeze
  TYPING = 'internal_chat.typing'.freeze
  MESSAGE_UPDATED = 'internal_chat.message.updated'.freeze
  ROOM_READ = 'internal_chat.room.read'.freeze

  pattr_initialize [:room!]

  def message_created(message)
    broadcast(MESSAGE_CREATED, message.push_event_data)
  end

  # Edited, deleted or reacted to
  def message_updated(message)
    broadcast(MESSAGE_UPDATED, message.push_event_data)
  end

  # A member read the room up to now: the senders' ticks turn into "visto"
  def room_read(member)
    broadcast(ROOM_READ, { room_id: room.id, user_id: member.user_id, last_read_at: member.last_read_at.to_i }, except: member.user)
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
