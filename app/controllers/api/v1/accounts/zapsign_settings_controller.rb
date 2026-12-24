# Configuração › Integração › ZapSign (administrators): the account's ZapSign key, in the
# production or test (sandbox) environment, and the contract model of each kind of term with
# its fixed values, used by the conversation's Contratos tab and the AI agents'
# gerar_contrato. The key is stored as the account's ZapSign credential and never sent back;
# blank keeps the saved one. Turning it off keeps the key and models; removing erases both
# (contracts already sent stay in the conversations).
class Api::V1::Accounts::ZapsignSettingsController < Api::V1::Accounts::BaseController
  ENVIRONMENTS = { 'production' => nil, 'sandbox' => 'https://sandbox.api.zapsign.com.br/api/v1' }.freeze

  before_action :check_admin_authorization?
  before_action :fetch_credential

  def show
    render json: present
  end

  def update
    return render json: { error: I18n.t('zapsign.settings.environment') }, status: :unprocessable_entity unless environment_valid?

    ActiveRecord::Base.transaction do
      save_credential if params[:api_key].present? || @credential.persisted?
      save_models if params.key?(:models)
    end
    render json: present
  end

  def destroy
    ActiveRecord::Base.transaction do
      @credential.destroy! if @credential.persisted?
      setting = AgentToolSetting.for(Current.account)
      setting.update!(config: setting.config.except('contratos'))
    end
    head :ok
  end

  # Lists the models with the saved key
  def test
    client = Zapsign::Client.for(Current.account, even_off: true)
    return render json: { error: I18n.t('zapsign.errors.no_credential') }, status: :unprocessable_entity if client.nil?

    render json: { message: I18n.t('zapsign.settings.test_ok', count: client.templates.size) }
  rescue Zapsign::Client::Error => e
    render json: { error: I18n.t('zapsign.errors.api', error: e.message) }, status: :unprocessable_entity
  end

  private

  def fetch_credential
    @credential = Current.account.credentials.find_or_initialize_by(provider: 'zapsign') { |credential| credential.name = 'ZapSign' }
  end

  def enabled?
    ActiveModel::Type::Boolean.new.cast(params[:enabled])
  end

  def environment_valid?
    params[:environment].blank? || ENVIRONMENTS.key?(params[:environment])
  end

  def save_credential
    @credential.api_key = params[:api_key].strip if params[:api_key].present?
    @credential.base_url = ENVIRONMENTS[params[:environment]] if params[:environment].present?
    @credential.settings = @credential.settings.to_h.merge('disabled' => !enabled?) if params.key?(:enabled)
    @credential.save!
  end

  def save_models
    setting = AgentToolSetting.for(Current.account)
    models = params.permit(models: {}).to_h['models'] || {}
    setting.update!(config: setting.config.merge('contratos' => models))
  end

  def present
    {
      configured: @credential.persisted?, masked_key: @credential.persisted? ? @credential.masked_key : nil,
      enabled: !Zapsign::Client.off?(@credential),
      environment: @credential.base_url.present? ? 'sandbox' : 'production',
      models: AgentToolSetting.for(Current.account).contract_models
    }
  end
end
