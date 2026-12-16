# The agent's assistant (Copilot): a question with the panel's history, inside a
# conversation or not, and the actions the agent confirms. Off until an administrator links
# a credential to it in Settings › IA.
class Api::V1::Accounts::AssistantController < Api::V1::Accounts::BaseController
  FEATURE = 'copilot'.freeze

  before_action :fetch_setting, except: [:status]
  before_action :fetch_conversation, only: [:chat, :execute]
  before_action :check_admin_authorization?, only: [:tools]

  # Whether the panels show the assistant: any agent may ask
  def status
    setting = Current.account.ai_feature_settings.find_by(feature: FEATURE)
    render json: { enabled: setting.present?, name: setting&.assistant_name, avatar_url: setting&.avatar_url }
  end

  def chat
    render json: Assistant::Runner.new(account: Current.account, user: Current.user, setting: @setting, conversation: @conversation,
                                       messages: params.require(:messages)).perform
  rescue Credentials::ChatCompletion::Error => e
    # 422, not 502: proxies in front of the app replace 502 answers with their own page
    render json: { error: I18n.t('assistant.errors.ai_failed', error: e.message) }, status: :unprocessable_entity
  end

  def execute
    result = toolbox.execute!(params.require(:tool), params.fetch(:arguments, {}).permit!.to_h)
    render json: { result: result }
  rescue Assistant::Toolbox::Error, Hubsoft::Client::Error, Mcp::Client::Error, ActiveRecord::RecordInvalid => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  # Every tool, for the switches of Settings › IA
  def tools
    conversation = Conversation.new(account: Current.account)
    catalog = Assistant::Toolbox.new(account: Current.account, user: Current.user, setting: @setting, conversation: conversation).catalog
    render json: { payload: catalog }
  end

  private

  def fetch_setting
    @setting = Current.account.ai_feature_settings.includes(:credential).find_by(feature: FEATURE)
    render_could_not_create_error(I18n.t('credentials.errors.feature_not_linked')) if @setting.nil?
  end

  def fetch_conversation
    return if params[:conversation_id].blank?

    @conversation = Current.account.conversations.find_by!(display_id: params[:conversation_id])
    authorize(@conversation, :show?)
  end

  def toolbox
    Assistant::Toolbox.new(account: Current.account, user: Current.user, setting: @setting, conversation: @conversation)
  end
end
