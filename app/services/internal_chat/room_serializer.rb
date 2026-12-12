# Room data as one agent sees it: the other person's name for direct rooms, unread count,
# when the others last read it, last message, and each member's phone extension for the call button.
class InternalChat::RoomSerializer
  # SIP users look like "<tenant>_<extension>" or "<tenant>_<extension>_wss"
  EXTENSION_PATTERN = /_(\d+)(?:_wss)?\z/

  pattr_initialize [:viewer!, :account!]

  def serialize_many(rooms)
    extensions = extensions_by_user_id(rooms.flat_map(&:members).map(&:user_id).uniq)
    rooms.map { |room| serialize(room, extensions) }
  end

  def serialize(room, extensions = extensions_by_user_id(room.members.map(&:user_id)))
    {
      id: room.id,
      room_type: room.room_type,
      name: display_name(room),
      created_by_id: room.created_by_id,
      last_message_at: room.last_message_at&.to_i,
      last_message: room.messages.order(id: :desc).first&.push_event_data,
      unread_count: unread_count(room),
      read_receipts: read_receipts(room),
      members: room.general? ? [] : room.members.map { |member| member_data(member.user, extensions) }
    }
  end

  private

  def display_name(room)
    return room.name unless room.direct?

    other = room.members.map(&:user).find { |user| user.id != viewer.id }
    other&.available_name || room.name
  end

  def member_data(user, extensions)
    { id: user.id, name: user.available_name, thumbnail: user.avatar_url, extension: extensions[user.id] }
  end

  # When each other member last read the room, for the "visto" ticks; the general room,
  # with the whole account in it, has none
  def read_receipts(room)
    return {} if room.general?

    room.members.reject { |member| member.user_id == viewer.id }.to_h { |member| [member.user_id, member.last_read_at&.to_i] }
  end

  def unread_count(room)
    last_read_at = room.members.find { |member| member.user_id == viewer.id }&.last_read_at
    messages = room.messages.where.not(sender_id: viewer.id)
    messages = messages.where(InternalChat::Message.arel_table[:created_at].gt(last_read_at)) if last_read_at
    messages.count
  end

  def extensions_by_user_id(user_ids)
    AgentSipCredential.where(account: account, user_id: user_ids).pluck(:user_id, :sip_username).to_h do |user_id, sip_username|
      [user_id, sip_username[EXTENSION_PATTERN, 1]]
    end
  end
end
