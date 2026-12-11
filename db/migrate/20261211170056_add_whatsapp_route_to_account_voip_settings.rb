class AddWhatsappRouteToAccountVoipSettings < ActiveRecord::Migration[7.1]
  def change
    # PBX route that calls the customer's WhatsApp: its identifier is dialed before the number
    add_column :account_voip_settings, :whatsapp_route_enabled, :boolean, default: false, null: false
    add_column :account_voip_settings, :whatsapp_route_prefix, :string, default: '', null: false
  end
end
