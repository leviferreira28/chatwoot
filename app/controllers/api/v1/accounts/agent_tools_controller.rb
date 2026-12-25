# "Ferramentas" settings screen: the AI agents' tools, which are on, the numbers of their
# fixed rules, a test bench and the log of calls. A test always runs as a simulation, in a
# test session of the administrator (no conversation): reading tools ask HubSoft for real,
# actions only describe what they would do.
class Api::V1::Accounts::AgentToolsController < Api::V1::Accounts::BaseController
  TEST_AGENT = 'Teste'.freeze

  before_action -> { check_authorization(AgentToolSetting) }
  before_action :fetch_setting

  def index
    render json: payload
  end

  def settings
    attributes = { config: @setting.config.merge(config_params) }
    attributes[:disabled_tools] = Array(params[:disabled_tools]).map(&:to_s) if params.key?(:disabled_tools)
    # The key is never shown again; blank keeps the saved one. A key Google refuses isn't saved,
    # so a wrong one shows here and not as a missing address in a conversation.
    if params[:google_maps_api_key].present?
      check_google_maps_key!(params[:google_maps_api_key])
      attributes[:google_maps_api_key] = params[:google_maps_api_key].strip
    end
    @setting.update!(attributes)
    render json: payload
  rescue GoogleMaps::ReverseGeocode::Error => e
    render_could_not_create_error(I18n.t('agent_tools.errors.google_maps_key', error: e.message))
  end

  def run
    tool = AgentTools::Registry.find(params.require(:tool))
    return render_could_not_create_error(I18n.t('agent_tools.errors.unknown_tool')) if tool.nil?

    context.state.reset! if ActiveModel::Type::Boolean.new.cast(params[:reset])
    result = AgentTools::Runner.new(context: context).perform(tool.tool_name, tool_arguments(tool))
    render json: { result: result, session: session_summary }
  end

  def runs
    records = Current.account.agent_tool_runs.includes(:conversation).latest
    records = records.where(tool: params[:tool]) if params[:tool].present?
    render json: { payload: records.map { |record| present_run(record) } }
  end

  private

  # One address lookup of a fixed point (Serrinha, BA): Google answers it with any valid key
  def check_google_maps_key!(key)
    GoogleMaps::ReverseGeocode.new(key.strip, -11.6646, -39.0075).perform
  end

  def fetch_setting
    @setting = AgentToolSetting.for(Current.account)
  end

  def payload
    { tools: AgentTools::Registry.catalog(Current.account, @setting), config: @setting.config_with_defaults,
      google_maps_key_saved: @setting.google_maps_api_key.present?, contract_signers: @setting.contract_signers,
      limits: AgentToolSetting::NUMBERS.transform_values { |(default, range)| { default: default, min: range.min, max: range.max } } }
  end

  def config_params
    values = params.fetch(:config, {}).permit(*AgentToolSetting::NUMBERS.keys, :id_crm, :assinador, vencimentos: {}).to_h
    terms = params.dig(:config, :kzplay_termos)
    terms.nil? ? values : values.merge('kzplay_termos' => Array(terms).map(&:to_s))
  end

  def context
    @context ||= AgentTools::Context.new(account: Current.account, user: Current.user, agent: TEST_AGENT, simulate: true,
                                         test_phone: params[:phone])
  end

  # Only the parameters the tool declares
  def tool_arguments(tool)
    keys = tool::PARAMETERS[:properties].keys.map(&:to_s)
    params.fetch(:arguments, {}).permit(*keys).to_h
  end

  def session_summary
    state = context.state
    { customers: state.customers.size, contracts: state.contracts.size, selected_contract: state.data['contrato_selecionado'],
      invoices: state.invoices.size }
  end

  def present_run(record)
    record.slice(:id, :tool, :agent, :status, :simulated, :input, :message, :duration_ms, :conversation_id, :created_at)
          .merge(conversation_display_id: record.conversation&.display_id)
  end
end
