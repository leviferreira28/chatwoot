class InternalChat::Member < ApplicationRecord
  belongs_to :room, class_name: 'InternalChat::Room'
  belongs_to :user

  validates :user_id, uniqueness: { scope: :room_id }
end
