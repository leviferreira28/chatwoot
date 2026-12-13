# Who a conversation folder is shared with: one agent or one team per row
class ConversationFolderShare < ApplicationRecord
  belongs_to :conversation_folder
  belongs_to :user, optional: true
  belongs_to :team, optional: true

  validate :agent_or_team

  private

  def agent_or_team
    errors.add(:base, 'share with one agent or one team') unless user_id.present? ^ team_id.present?
  end
end
