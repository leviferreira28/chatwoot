# "Credenciais" (administrators): the account's own API keys, and the global ones the Super
# Admin shared with it (read only); the ZapSign key lives in Integração › ZapSign. A key is
# never sent back, only its masked form; leaving it blank on edit keeps the saved one.
class Api::V1::Accounts::CredentialsController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_own_credential, only: [:update, :destroy]

  def index
    credentials = Credential.available_to(Current.account).where.not(provider: 'zapsign').order(:name)
    render json: { payload: credentials.map { |credential| present(credential) } }
  end

  def create
    credential = Current.account.credentials.create!(credential_params)
    render json: present(credential)
  end

  def update
    @credential.update!(credential_params.compact_blank.merge(credential_params.slice(:base_url, :default_model)))
    render json: present(@credential)
  end

  def destroy
    @credential.destroy!
    head :ok
  end

  def test
    render json: Credentials::Tester.new(credential: Credential.available_to(Current.account).find(params[:id])).perform
  end

  # The models of a saved credential (Settings › IA)
  def models
    render_models(Credential.available_to(Current.account).find(params[:id]))
  end

  # The models of a key being typed in the form; on edit, a blank key uses the saved one
  def preview_models
    credential = params[:id].present? ? Current.account.credentials.find(params[:id]) : Current.account.credentials.new
    credential.assign_attributes(credential_params.compact_blank)
    render_models(credential)
  end

  private

  def render_models(credential)
    render json: { payload: Credentials::ModelLister.new(credential: credential).perform }
  rescue Credentials::ModelLister::Error => e
    render json: { payload: [], error: e.message }
  end

  def fetch_own_credential
    @credential = Current.account.credentials.find(params[:id])
  end

  def credential_params
    params.require(:credential).permit(:name, :provider, :api_key, :base_url, :default_model)
  end

  def present(credential)
    {
      id: credential.id, name: credential.name, provider: credential.provider, base_url: credential.base_url,
      default_model: credential.default_model, masked_key: credential.masked_key, global: credential.global?
    }
  end
end
