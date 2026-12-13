# "Minhas pastas": folders that group conversations. Everyone who sees a folder (its creator
# and whoever it is shared with) can add and remove conversations; only the creator renames,
# shares or deletes it.
class Api::V1::Accounts::ConversationFoldersController < Api::V1::Accounts::BaseController
  before_action :set_folder, except: [:index, :create]
  before_action :ensure_owner, only: [:update, :destroy]

  def index
    folders = Current.account.conversation_folders.visible_to(Current.user).includes(:user, :shares).order(:name).to_a
    conversation_ids = display_ids_by_folder(folders.map(&:id))
    render json: folders.map { |folder| folder_json(folder, conversation_ids.fetch(folder.id, [])) }
  end

  def create
    folder = Current.account.conversation_folders.new(user: Current.user, **folder_params)
    ConversationFolder.transaction do
      folder.save!
      folder.share_with!(**share_params) if sharing_given?
    end
    render json: folder_json(folder, [])
  end

  def update
    ConversationFolder.transaction do
      @folder.update!(folder_params)
      @folder.share_with!(**share_params) if sharing_given?
    end
    render json: folder_json(@folder.reload, display_ids_by_folder([@folder.id]).fetch(@folder.id, []))
  end

  def destroy
    @folder.destroy!
    head :ok
  end

  # POST: adds the conversations (display ids) the user can see
  def add_conversations
    added = @folder.add_conversations!(permitted_conversations.pluck(:id))
    render json: { added: added, conversation_ids: display_ids_by_folder([@folder.id]).fetch(@folder.id, []) }
  end

  # DELETE: takes the conversations (display ids) out of the folder
  def remove_conversations
    @folder.items.where(conversation_id: Current.account.conversations.where(display_id: display_ids_param).select(:id)).delete_all
    render json: { conversation_ids: display_ids_by_folder([@folder.id]).fetch(@folder.id, []) }
  end

  private

  def set_folder
    @folder = Current.account.conversation_folders.visible_to(Current.user).find(params[:id])
  end

  def ensure_owner
    render_could_not_create_error(I18n.t('conversations.folders.owner_only')) unless @folder.owned_by?(Current.user)
  end

  def folder_params
    params.permit(:name, :color).to_h.symbolize_keys
  end

  def sharing_given?
    params.key?(:shared_user_ids) || params.key?(:shared_team_ids)
  end

  def share_params
    { user_ids: params.fetch(:shared_user_ids, []), team_ids: params.fetch(:shared_team_ids, []) }
  end

  def display_ids_param
    Array(params.require(:conversation_ids))
  end

  def permitted_conversations
    scope = Current.account.conversations.where(display_id: display_ids_param)
    Conversations::PermissionFilterService.new(scope, Current.user, Current.account).perform
  end

  def display_ids_by_folder(folder_ids)
    ConversationFolderItem.joins(:conversation).where(conversation_folder_id: folder_ids)
                          .pluck(:conversation_folder_id, Conversation.arel_table[:display_id])
                          .group_by(&:first).transform_values { |pairs| pairs.map(&:last) }
  end

  def folder_json(folder, conversation_ids)
    {
      id: folder.id, name: folder.name, color: folder.color,
      owner: { id: folder.user_id, name: folder.user&.available_name }, is_owner: folder.owned_by?(Current.user),
      shared_user_ids: folder.shares.filter_map(&:user_id), shared_team_ids: folder.shares.filter_map(&:team_id),
      conversation_ids: conversation_ids
    }
  end
end
