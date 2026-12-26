# "Agentes" (administrators): the account's AI agents, the channels they answer (with the
# agent that takes the first message) and the preview of the prompt an agent would receive,
# built from the form as it is, saved or not.
class Api::V1::Accounts::AiAgentsController < Api::V1::Accounts::BaseController
  FIELDS = [:name, :role, :handoff_description, :prompt, :internal_base, :credential_id, :model, :reasoning_effort,
            :default_reason_id, :active, :template_key, :template_version,
            { tools: [], fallbacks: [:credential_id, :model], followup: AiAgentFollowup::FOLLOWUP_DEFAULTS.keys, template_values: {},
              template_snapshot: [:prompt, :internal_base, :handoff_description, { tools: [] }] }].freeze
  TEST_PROMPT = 'Responda apenas: ok'.freeze

  before_action -> { check_authorization(AiAgent) }
  before_action :fetch_agent, only: [:update, :destroy, :avatar, :destroy_avatar]

  def index
    agents = Current.account.ai_agents.ordered
    render json: { payload: agents.map { |agent| present(agent) }, channels: channels, template_versions: AiAgents::Templates.versions }
  end

  def create
    render json: present(Current.account.ai_agents.create!(agent_params))
  end

  # "Uso do modelo reserva": the answers of the period (hoje, 7 or 30 days), by agent
  def model_usage
    period = params[:period].presence || 'today'
    return render_could_not_create_error(I18n.t('ai_agents.errors.period')) unless AiAgents::ModelUsage::PERIODS.key?(period)

    render json: AiAgents::ModelUsage.new(account: Current.account, period: period, agent_name: params[:agent]).perform
  end

  def update
    @agent.update!(agent_params)
    render json: present(@agent)
  end

  def destroy
    @agent.destroy!
    head :ok
  end

  # The photo shown on the agent's messages in the conversation (multipart "avatar")
  def avatar
    @agent.update!(avatar: params.require(:avatar))
    render json: present(@agent)
  end

  def destroy_avatar
    @agent.avatar.purge
    render json: present(@agent.reload)
  end

  # Novo agente › Usar um modelo: one agent per role, with the products and company data it asks
  def templates
    render json: { payload: AiAgents::Templates.all }
  end

  # The template filled with the company's data (products offered and their names, cities...),
  # for a new agent or to update one created from it ("Atualizar pelo modelo"). Nothing is saved:
  # the editor opens with it to review.
  def render_template
    agent = AiAgents::Templates.render(params.require(:key), params.fetch(:values, ActionController::Parameters.new).permit!.to_h)
    return head :not_found if agent.nil?

    render json: agent
  end

  # "Atualizar pelo modelo" / "Vincular a um modelo": the template filled with the company's data
  # and, section by section, how it meets the agent's texts as they are in the form (see
  # AiAgents::TemplateMerge). The snapshot is the saved agent's, when it came from this template.
  def template_merge
    rendered = AiAgents::Templates.render(params.require(:key), params.fetch(:values, ActionController::Parameters.new).permit!.to_h)
    return head :not_found if rendered.nil?

    render json: rendered.merge(merge: AiAgents::TemplateMerge.new(rendered: rendered.stringify_keys, current: merge_current,
                                                                   snapshot: merge_snapshot(rendered[:template_key])).perform)
  end

  def preview
    agent = params[:id].present? ? Current.account.ai_agents.find(params[:id]) : Current.account.ai_agents.new
    agent.assign_attributes(agent_params)
    render json: AiAgents::PromptBuilder.new(agent: agent).perform
  end

  # "Testar" in the model picker: a short message to one model, to catch a wrong key or a
  # model the service doesn't have before customers do
  def test_model
    credential = Credential.available_to(Current.account).ai.find(params.require(:credential_id))
    effort = params[:reasoning_effort].presence_in(AiAgent::REASONING_EFFORTS)
    Assistant::LlmClient.new(credential: credential, model: params.require(:model), reasoning_effort: effort)
                        .chat(system: TEST_PROMPT, messages: [{ role: 'user', content: 'oi' }], tools: [])
    render json: { ok: true }
  rescue Credentials::ChatCompletion::Error => e
    render json: { ok: false, error: e.message.truncate(200) }
  end

  # [{ inbox_id, ai_agent_id }]: an agent turns the channel on, none turns it off
  def channels_update
    AiAgents::ChannelAssignment.new(account: Current.account, assignments: channel_params).perform
    render json: { channels: channels }
  end

  private

  def fetch_agent
    @agent = Current.account.ai_agents.find(params[:id])
  end

  def agent_params
    params.require(:ai_agent).permit(*FIELDS)
  end

  def merge_current
    params.fetch(:current, ActionController::Parameters.new).permit(:prompt, :internal_base, :handoff_description, tools: []).to_h
  end

  def merge_snapshot(key)
    agent = Current.account.ai_agents.find_by(id: params[:id])
    agent&.template_key == key ? agent.template_snapshot.to_h : {}
  end

  def channel_params
    params.require(:channels).map { |channel| channel.permit(:inbox_id, :ai_agent_id).to_h.symbolize_keys }
  end

  def channels
    assigned = Current.account.ai_agent_inboxes.pluck(:inbox_id, :ai_agent_id).to_h
    transports = hybrid_transports
    Current.account.inboxes.not_archived.includes(:agent_bot).order(:name).map do |inbox|
      # An Agent Bot on the channel answers too: the screen warns when both are on. A transport
      # (transport_for: the hybrid channel it sends for) cannot get an agent.
      { inbox_id: inbox.id, name: inbox.name, channel_type: inbox.channel_type, ai_agent_id: assigned[inbox.id],
        agent_bot: inbox.agent_bot&.name, transport_for: transports[inbox.id] }
    end
  end

  # { transport inbox id => name of the hybrid channel it sends for }
  def hybrid_transports
    Channel::Whatsapp.where(account_id: Current.account.id).where.not(hybrid_transport_inbox_id: nil).includes(:inbox)
                     .to_h { |channel| [channel.hybrid_transport_inbox_id, channel.inbox.name] }
  end

  def present(agent)
    agent.slice(:id, :name, :role, :handoff_description, :prompt, :internal_base, :tools, :credential_id, :model, :reasoning_effort, :fallbacks,
                :default_reason_id, :active, :updated_at, :template_key, :template_values, :template_version)
         .merge(credential_name: agent.credential&.name, channel_count: agent.ai_agent_inboxes.size, avatar_url: agent.avatar_url,
                followup: agent.followup_settings)
  end
end
