# Conversation list of one of "Minhas pastas" (params[:folder_id]): only folders the user
# owns or that are shared with them
module ConversationFolderFilter
  private

  def filter_by_folder
    return if params[:folder_id].blank?

    folder = current_account.conversation_folders.visible_to(current_user).find(params[:folder_id])
    @conversations = @conversations.where(id: folder.items.select(:conversation_id))
  end
end
