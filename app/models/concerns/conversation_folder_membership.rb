# Conversations agents grouped in "Minhas pastas" leave every folder once resolved
module ConversationFolderMembership
  extend ActiveSupport::Concern

  included do
    has_many :conversation_folder_items, dependent: :delete_all
    after_update_commit :leave_folders, if: -> { saved_change_to_status? && resolved? }
  end

  private

  def leave_folders
    conversation_folder_items.delete_all
  end
end
