# "Rede" tab of the HubSoft panel: drop the connection, clear the MAC bound to the
# authentication and show the PPPoE login and password, always from a conversation.
class Api::V1::Accounts::HubsoftNetworkController < Api::V1::Accounts::BaseController
  include OpenConversationRequired
  before_action :fetch_setting
  before_action :fetch_conversation
  before_action :ensure_open_conversation, only: [:run]

  def run
    action = params.require(:network_action)
    return render_could_not_create_error(I18n.t('hubsoft.errors.network_action')) unless Hubsoft::NetworkActionService::ACTIONS.include?(action)

    message = Hubsoft::NetworkActionService.new(
      client: client, user: Current.user, service_id: service_id, action: action, conversation: @conversation
    ).perform
    render json: { message: message }
  end

  def pppoe
    return render_could_not_create_error(I18n.t('hubsoft.errors.pppoe_hidden')) unless @setting.pppoe_password_visible?

    credentials = Hubsoft::PppoeCredentialsService.new(client: client, service_id: service_id).perform
    AuditEntry.record!(action: 'pppoe_viewed', screen: 'hubsoft',
                       target: { record: @conversation, label: "##{@conversation.display_id} · #{credentials[:login]}",
                                 account_id: Current.account.id })
    response.headers['Cache-Control'] = 'no-store'
    render json: credentials
  end

  rescue_from Hubsoft::Client::Error do |error|
    render_could_not_create_error(error.message)
  end

  private

  def fetch_setting
    @setting = Current.account.hubsoft_setting
    render_could_not_create_error(I18n.t('hubsoft.errors.not_configured')) unless @setting&.enabled?
  end

  def fetch_conversation
    @conversation = Current.account.conversations.find_by!(display_id: params.require(:conversation_id))
    authorize(@conversation, :show?)
  end

  def service_id
    params.require(:service_id).to_i
  end

  def client
    @client ||= Hubsoft::Client.new(@setting)
  end
end
