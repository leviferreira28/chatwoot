# == Schema Information
#
# Table name: conversation_participants
#
#  id              :bigint           not null, primary key
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  account_id      :bigint           not null
#  conversation_id :bigint           not null
#  user_id         :bigint           not null
#
# Indexes
#
#  index_conversation_participants_on_account_id                   (account_id)
#  index_conversation_participants_on_conversation_id              (conversation_id)
#  index_conversation_participants_on_user_id                      (user_id)
#  index_conversation_participants_on_user_id_and_conversation_id  (user_id,conversation_id) UNIQUE
#
class ConversationParticipant < ApplicationRecord
  validates :account_id, presence: true
  validates :conversation_id, presence: true
  validates :user_id, presence: true
  validates :user_id, uniqueness: { scope: [:conversation_id] }
  validate :ensure_inbox_access, unless: :invited

  # KzNet: a colleague who accepted an invitation ("Convidar colega") joins even without
  # access to the conversation's inbox
  attr_accessor :invited

  belongs_to :account
  belongs_to :conversation
  belongs_to :user

  before_validation :ensure_account_id
  after_commit :invalidate_filtered_unread_count_visibility, on: [:create, :destroy]
  after_destroy_commit :forget_invited_agent

  private

  def ensure_account_id
    self.account_id = conversation&.account_id
  end

  def ensure_inbox_access
    errors.add(:user, 'must have inbox access') if conversation && conversation.inbox.assignable_agents.exclude?(user)
  end

  # Leaving the conversation also takes it off the guest's Andamento tab
  def forget_invited_agent
    conversation&.remove_invited_agent!(user_id)
  end

  def invalidate_filtered_unread_count_visibility
    ::Conversations::UnreadCounts::FilteredCountInvalidator.new(account).user_visibility_changed!(user_id: user_id)
  end
end
