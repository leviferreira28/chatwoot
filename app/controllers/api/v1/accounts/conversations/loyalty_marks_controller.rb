# "Fidelizar cliente": marks the customer to be kept for the conversation's agent when it
# closes. Needs the account's loyalty period; agents need the account to allow it, or a
# permission group with "Fidelizar".
class Api::V1::Accounts::Conversations::LoyaltyMarksController < Api::V1::Accounts::Conversations::BaseController
  before_action :ensure_allowed

  def create
    return render_could_not_create_error(I18n.t('conversations.loyalty.no_agent')) unless @conversation.open? && @conversation.assignee_id

    @conversation.mark_loyalty!
    @conversation.audit_action!('loyalty_mark', 'agent' => [nil, @conversation.assignee&.available_name])
    render json: { additional_attributes: @conversation.additional_attributes, updated_at: @conversation.updated_at.to_f }
  end

  def destroy
    @conversation.unmark_loyalty!
    @conversation.audit_action!('loyalty_unmark')
    render json: { additional_attributes: @conversation.additional_attributes, updated_at: @conversation.updated_at.to_f }
  end

  private

  def ensure_allowed
    return render_could_not_create_error(I18n.t('conversations.loyalty.disabled')) if Current.account.loyalty_days.blank?
    return if loyalty_allowed?

    render_could_not_create_error(I18n.t('conversations.loyalty.not_allowed'))
  end

  # Administrators and a permission group with "Fidelizar" keep any customer; with no group,
  # agents keep their own customers when the account lets them
  def loyalty_allowed?
    account_user = Current.account_user
    return account_user.kz_allowed?('mark_loyalty') if account_user.administrator? || account_user.permission_group

    account_user.kz_allowed?('mark_loyalty') && @conversation.assignee_id == Current.user.id
  end
end
