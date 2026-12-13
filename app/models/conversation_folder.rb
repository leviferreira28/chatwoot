# "Minhas pastas": an agent groups conversations to act on all of them at once (send a
# message, close, transfer, labels). The creator may share the folder with agents or teams;
# only the creator renames, shares or deletes it. A conversation leaves every folder when it
# is resolved.
class ConversationFolder < ApplicationRecord
  NAME_MAX_LENGTH = 40
  COLORS = %w[blue teal green amber orange ruby purple slate].freeze
  MAX_PER_USER = 30
  MAX_CONVERSATIONS = 300

  belongs_to :account
  belongs_to :user
  has_many :shares, class_name: 'ConversationFolderShare', dependent: :delete_all
  has_many :items, class_name: 'ConversationFolderItem', dependent: :delete_all
  has_many :conversations, through: :items

  validates :name, presence: true, length: { maximum: NAME_MAX_LENGTH }
  validates :color, inclusion: { in: COLORS }
  validate :within_folder_limit, on: :create

  # The user's own folders and those shared with them or with one of their teams
  scope :visible_to, lambda { |user|
    shared = ConversationFolderShare.where(user_id: user.id).or(ConversationFolderShare.where(team_id: user.team_ids))
    where(user_id: user.id).or(where(id: shared.select(:conversation_folder_id)))
  }

  def owned_by?(user)
    user_id == user.id
  end

  # Replaces who the folder is shared with. Ids outside the account raise RecordNotFound.
  def share_with!(user_ids:, team_ids:)
    users = account.users.find(Array(user_ids).map(&:to_i).uniq - [user_id])
    teams = account.teams.find(Array(team_ids).map(&:to_i).uniq)
    transaction do
      shares.delete_all
      users.each { |shared_user| shares.create!(user: shared_user) }
      teams.each { |team| shares.create!(team: team) }
    end
  end

  # Adds the conversations not in the folder yet, up to MAX_CONVERSATIONS
  def add_conversations!(conversation_ids)
    room = MAX_CONVERSATIONS - items.count
    new_ids = (conversation_ids - items.pluck(:conversation_id)).first([room, 0].max)
    new_ids.each { |conversation_id| items.create!(conversation_id: conversation_id) }
    new_ids.size
  end

  private

  def within_folder_limit
    return if account.blank? || user.blank?
    return if ConversationFolder.where(account_id: account_id, user_id: user_id).count < MAX_PER_USER

    errors.add(:base, I18n.t('conversations.folders.limit', count: MAX_PER_USER))
  end
end
