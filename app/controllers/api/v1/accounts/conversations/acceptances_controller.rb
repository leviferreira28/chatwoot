# "Iniciar atendimento": the agent the conversation reached starts it, which unblocks the
# reply box (the dashboard then sends the standard greeting)
class Api::V1::Accounts::Conversations::AcceptancesController < Api::V1::Accounts::Conversations::BaseController
  def create
    unless @conversation.awaiting_accept? && @conversation.assignee_id == Current.user.id
      return render_could_not_create_error(I18n.t('conversations.acceptance.not_yours'))
    end

    @conversation.accept!
    render json: { additional_attributes: @conversation.additional_attributes, updated_at: @conversation.updated_at.to_f }
  end
end
