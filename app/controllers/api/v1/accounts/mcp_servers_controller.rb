# "Servidores MCP" (administrators): outside tools for the agent's assistant, such as n8n
# workflows published with the MCP Server Trigger. "sync" reads the server's tools; only the
# ones switched on reach the assistant, and each call is confirmed by the agent.
class Api::V1::Accounts::McpServersController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_server, only: [:update, :destroy, :sync]

  def index
    render json: { payload: Current.account.mcp_servers.order(:name).map { |server| present(server) } }
  end

  def create
    server = Current.account.mcp_servers.create!(server_params)
    render json: present(synced(server))
  end

  def update
    @server.update!(server_params)
    render json: present(@server)
  end

  def destroy
    @server.destroy!
    head :ok
  end

  def sync
    render json: present(synced(@server))
  end

  private

  def fetch_server
    @server = Current.account.mcp_servers.find(params[:id])
  end

  def server_params
    params.require(:mcp_server).permit(:name, :url, :auth_header, :credential_id, :enabled, enabled_tools: [])
  end

  # Reads the tools; a new server starts with all of them switched on
  def synced(server)
    tools = Mcp::Client.new(server: server).list_tools
    enabled = server.synced_at.nil? ? tools.pluck('name') : server.enabled_tools & tools.pluck('name')
    server.update!(tools: tools, enabled_tools: enabled, synced_at: Time.current, last_error: nil)
    server
  rescue Mcp::Client::Error => e
    server.update!(last_error: e.message.truncate(250))
    server
  end

  def present(server)
    server.slice(:id, :name, :url, :auth_header, :credential_id, :enabled, :enabled_tools, :last_error, :synced_at)
          .merge(tools: server.tools.map { |tool| tool.slice('name', 'description') })
  end
end
