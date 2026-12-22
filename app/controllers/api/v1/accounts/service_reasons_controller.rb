# "Motivos de atendimento": the reasons the AI agents pick when they transfer or close a
# conversation, each with its team, label and HubSoft atendimento and service order types.
class Api::V1::Accounts::ServiceReasonsController < Api::V1::Accounts::BaseController
  before_action -> { check_authorization(ServiceReason) }
  before_action :fetch_reason, only: [:update, :destroy]

  def index
    render json: { payload: Current.account.service_reasons.includes(:team).ordered.map { |reason| present(reason) } }
  end

  def create
    reason = Current.account.service_reasons.create!(reason_params)
    render json: present(reason)
  end

  def update
    @reason.update!(reason_params)
    render json: present(@reason)
  end

  def destroy
    @reason.destroy!
    head :ok
  end

  # The HubSoft atendimento and service order types to pick from; empty without HubSoft
  def hubsoft_options
    setting = Current.account.hubsoft_setting
    return render json: { ticket_types: [], order_types: [] } unless setting&.enabled?

    lists = Hubsoft::ConfigurationLists.new(client: Hubsoft::Client.new(setting))
    render json: { ticket_types: lists.ticket_types, order_types: lists.order_types }
  end

  def import_template
    created = ServiceReason.import_kznet_template(Current.account)
    render json: { created: created }
  end

  private

  def fetch_reason
    @reason = Current.account.service_reasons.find(params[:id])
  end

  def reason_params
    params.require(:service_reason).permit(:name, :description, :instructions, :team_id, :label_title, :hubsoft_ticket_type_id,
                                           :hubsoft_order_type_id, :disables_order, :auto_close, :active, :priority)
  end

  def present(reason)
    reason.slice(:id, :name, :description, :instructions, :team_id, :label_title, :hubsoft_ticket_type_id, :hubsoft_order_type_id,
                 :disables_order, :auto_close, :active, :priority).merge(team_name: reason.team&.name)
  end
end
