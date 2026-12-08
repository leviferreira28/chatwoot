# The current agent's softphone login for this account. Each agent only ever reads or
# changes their own credentials, so no policy beyond account membership is needed.
class Api::V1::Accounts::SipCredentialsController < Api::V1::Accounts::BaseController
  def show
    @sip_credential = current_credential
  end

  def update
    @sip_credential = current_credential || AgentSipCredential.new(account: Current.account, user: Current.user)
    attributes = permitted_params
    # A blank password on an existing login keeps the saved one, since the form never shows it
    attributes = attributes.except(:sip_password) if attributes[:sip_password].blank? && @sip_credential.persisted?
    @sip_credential.update!(attributes)
    render :show
  end

  def destroy
    current_credential&.destroy!
    head :ok
  end

  private

  def current_credential
    AgentSipCredential.find_by(account: Current.account, user: Current.user)
  end

  def permitted_params
    params.require(:sip_credential).permit(:sip_username, :sip_password)
  end
end
