# Agent-to-agent chat room. `direct` rooms have exactly two members, `group` rooms are
# named and managed by their members, and each account has one `general` room that every
# agent of the account can read and write.
class InternalChat::Room < ApplicationRecord
  belongs_to :account
  belongs_to :created_by, class_name: 'User', optional: true
  has_many :members, class_name: 'InternalChat::Member', dependent: :delete_all
  has_many :users, through: :members
  has_many :messages, class_name: 'InternalChat::Message', dependent: :destroy_async

  # scopes: false because a `group` scope would override ActiveRecord#group (GROUP BY)
  enum :room_type, { direct: 0, group: 1, general: 2 }, scopes: false

  validates :name, presence: true, length: { maximum: 80 }, if: :group?
  validates :room_type, uniqueness: { scope: :account_id }, if: :general?

  scope :visible_to, lambda { |user|
    where(room_type: :general).or(where(id: InternalChat::Member.where(user_id: user.id).select(:room_id)))
  }

  def self.general_for(account)
    find_or_create_by!(account: account, room_type: :general) { |room| room.name = 'Geral' }
  end

  def self.direct_between(account, user, other_user)
    shared_room_ids = InternalChat::Member.where(user_id: user.id).select(:room_id)
    where(room_type: :direct, account: account, id: shared_room_ids).joins(:members).find_by(internal_chat_members: { user_id: other_user.id })
  end

  # Users who receive realtime events for this room
  def audience
    general? ? account.users : users
  end

  def accessible_by?(user)
    general? || members.exists?(user_id: user.id)
  end
end
