# Hybrid mode of an official WhatsApp inbox: which unofficial WhatsApp inbox (if any) sends
# its messages, and the ones it can choose from.
class Api::V1::Accounts::Inboxes::HybridModesController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?
  before_action :fetch_channel

  def show
    render json: present
  end

  def update
    transport_id = params[:transport_inbox_id].presence
    transport = transport_id && Current.account.inboxes.find(transport_id)
    @channel.assign_hybrid_transport!(transport)
    render json: present
  end

  private

  def fetch_channel
    @channel = Current.account.inboxes.find(params[:inbox_id]).channel
    raise ActiveRecord::RecordNotFound unless @channel.is_a?(Channel::Whatsapp) && @channel.provider == 'whatsapp_cloud'
  end

  def present
    connections = EvolutionGoConnection.where(account_id: Current.account.id).includes(:inbox).order(:id)
    {
      transport_inbox_id: @channel.hybrid_transport_inbox_id,
      options: connections.map { |connection| { id: connection.inbox_id, name: connection.inbox.name, status: connection.status } }
    }
  end
end
