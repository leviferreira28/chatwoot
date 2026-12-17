# Inactive inboxes (Inboxes::ActivationService) send nothing: no new conversations and no
# replies; private notes still go
module InactiveInboxGuard
  extend ActiveSupport::Concern

  private

  def ensure_inbox_active_for_new_conversation
    render_inactive_inbox if @inbox&.inactive?
  end

  def ensure_inbox_active_for_reply
    return if ActiveModel::Type::Boolean.new.cast(params[:private])

    render_inactive_inbox if @conversation.inbox.inactive?
  end

  def render_inactive_inbox
    render json: { error: I18n.t('inboxes.errors.inactive') }, status: :unprocessable_entity
  end
end
