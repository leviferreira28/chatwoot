# "Filtros de mensagens" (administrators): customer messages that never reach the AI agents.
# The account gets the default filters on its first visit, once.
class Api::V1::Accounts::AiAgentFiltersController < Api::V1::Accounts::BaseController
  DEFAULTS_FLAG = 'filtros_padrao_criados'.freeze

  before_action -> { check_authorization(AiAgentFilter) }
  before_action :fetch_filter, only: [:update, :destroy]

  def index
    create_defaults_once
    render json: { payload: Current.account.ai_agent_filters.ordered }
  end

  def create
    render json: Current.account.ai_agent_filters.create!(filter_params)
  end

  def update
    @filter.update!(filter_params)
    render json: @filter
  end

  def destroy
    @filter.destroy!
    head :ok
  end

  private

  def fetch_filter
    @filter = Current.account.ai_agent_filters.find(params[:id])
  end

  def filter_params
    params.require(:ai_agent_filter).permit(:match_type, :pattern, :scope, :filter_action, :reply_text, :active,
                                            inbox_ids: [], phones: [])
  end

  def create_defaults_once
    setting = AgentToolSetting.for(Current.account)
    return if setting.config[DEFAULTS_FLAG]

    AiAgentFilter.transaction do
      AiAgentFilter.create_defaults(Current.account)
      setting.update!(config: setting.config.merge(DEFAULTS_FLAG => true))
    end
  end
end
