# Profile photo of an agent, set by an administrator in the agents settings. It shows next
# to the agent's messages in the conversation, like the sender's photo on WhatsApp.
class Api::V1::Accounts::Agents::AvatarsController < Api::V1::Accounts::BaseController
  before_action :fetch_agent
  before_action :check_authorization

  def update
    @agent.avatar.attach(params.require(:avatar))
    @agent.save!
    render json: { id: @agent.id, thumbnail: @agent.avatar_url }
  end

  def destroy
    @agent.avatar.purge if @agent.avatar.attached?
    render json: { id: @agent.id, thumbnail: @agent.avatar_url }
  end

  private

  def fetch_agent
    @agent = Current.account.users.find(params[:agent_id])
  end

  def check_authorization
    authorize(User, :update?)
  end
end
