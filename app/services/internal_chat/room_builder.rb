# Creates direct and group rooms. A direct room is reused when the two agents already have one.
class InternalChat::RoomBuilder
  pattr_initialize [:account!, :user!]

  def direct_with(other_user)
    existing = InternalChat::Room.direct_between(account, user, other_user)
    return existing if existing

    create_room(room_type: :direct, user_ids: [user.id, other_user.id])
  end

  def group(name:, user_ids:)
    create_room(room_type: :group, name: name, user_ids: ([user.id] + user_ids).uniq)
  end

  private

  def create_room(room_type:, user_ids:, name: nil)
    room = InternalChat::Room.transaction do
      room = InternalChat::Room.create!(account: account, room_type: room_type, name: name, created_by: user)
      user_ids.each { |user_id| room.members.create!(user_id: user_id) }
      room
    end
    InternalChat::Broadcaster.new(room: room).room_updated
    room
  end
end
