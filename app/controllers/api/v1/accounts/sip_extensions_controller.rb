# The account's extensions (the agents with a softphone login), for the phone's
# extension list: call a colleague or transfer a call to them. Only names and extension
# numbers are shown, never passwords.
class Api::V1::Accounts::SipExtensionsController < Api::V1::Accounts::BaseController
  def index
    credentials = AgentSipCredential.where(account: Current.account).where.not(user_id: Current.user.id).includes(:user)
    extensions = credentials.map do |credential|
      { user_id: credential.user_id, name: credential.user.available_name, extension: credential.extension }
    end
    render json: { payload: extensions.sort_by { |extension| extension[:name].to_s.downcase } }
  end
end
