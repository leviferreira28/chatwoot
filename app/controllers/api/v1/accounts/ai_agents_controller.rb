# "Agentes" (administrators): the account's AI agents, the channels they answer (with the
# agent that takes the first message) and the preview of the prompt an agent would receive,
# built from the form as it is, saved or not.
class Api::V1::Accounts::AiAgentsController < Api::V1::Accounts::BaseController
  FIELDS = [:name, :role, :handoff_description, :prompt, :internal_base, :credential_id, :model, :default_reason_id, :active,
            { tools: [], fallbacks: [:credential_id, :model] }].freeze

  before_action -> { check_authorization(AiAgent) }
  before_action :fetch_agent, only: [:update, :destroy]

  def index
    agents = Current.account.ai_agents.ordered
    render json: { payload: agents.map { |agent| present(agent) }, channels: channels }
  end

  def create
    render json: present(Current.account.ai_agents.create!(agent_params))
  end

  def update
    @agent.update!(agent_params)
    render json: present(@agent)
  end

  def destroy
    @agent.destroy!
    head :ok
  end

  # "Modelos prontos": one agent per role, to start from
  def templates
    render json: { payload: AiAgents::Templates.all }
  end

  def preview
    agent = params[:id].present? ? Current.account.ai_agents.find(params[:id]) : Current.account.ai_agents.new
    agent.assign_attributes(agent_params)
    render json: AiAgents::PromptBuilder.new(agent: agent).perform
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

  def channel_params
    params.require(:channels).map { |channel| channel.permit(:inbox_id, :ai_agent_id).to_h.symbolize_keys }
  end

  def channels
    assigned = Current.account.ai_agent_inboxes.pluck(:inbox_id, :ai_agent_id).to_h
    Current.account.inboxes.order(:name).map do |inbox|
      { inbox_id: inbox.id, name: inbox.name, channel_type: inbox.channel_type, ai_agent_id: assigned[inbox.id] }
    end
  end

  def present(agent)
    agent.slice(:id, :name, :role, :handoff_description, :prompt, :internal_base, :tools, :credential_id, :model, :fallbacks,
                :default_reason_id, :active, :updated_at)
         .merge(credential_name: agent.credential&.name, channel_count: agent.ai_agent_inboxes.size)
  end
end
