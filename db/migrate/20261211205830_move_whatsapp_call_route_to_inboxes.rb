class MoveWhatsappCallRouteToInboxes < ActiveRecord::Migration[7.1]
  def change
    # Each WhatsApp number has its own PBX route: the identifier dialed before the customer's number
    add_column :inboxes, :whatsapp_call_route, :string
    remove_column :account_voip_settings, :whatsapp_route_prefix, :string, default: '', null: false
  end
end
