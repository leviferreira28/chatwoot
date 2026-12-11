# Agents hand a conversation back to the bot by setting it pending (KzNet's "Enviar para o
# robô"). The account decides whether agents may (allowed until it is turned off);
# administrators always can.
module HandToBotPermissionConcern
  extend ActiveSupport::Concern

  included do
    before_action :check_hand_to_bot_permission, only: [:toggle_status]
  end

  private

  def check_hand_to_bot_permission
    return unless params[:status] == 'pending' && Current.user.is_a?(User)
    return if Current.account_user&.administrator? || Current.account.agents_hand_to_bot != false

    render json: { error: I18n.t('errors.conversation_tools.hand_to_bot_not_allowed') }, status: :forbidden
  end
end
