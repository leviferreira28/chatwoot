# A conversation inside a conversation folder
class ConversationFolderItem < ApplicationRecord
  belongs_to :conversation_folder
  belongs_to :conversation

  validates :conversation_id, uniqueness: { scope: :conversation_folder_id }
end
