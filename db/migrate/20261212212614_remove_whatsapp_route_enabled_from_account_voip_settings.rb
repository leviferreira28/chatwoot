# Calling the customer's WhatsApp is offered whenever the channel has its PBX route, so the
# account-wide switch is gone
class RemoveWhatsappRouteEnabledFromAccountVoipSettings < ActiveRecord::Migration[7.1]
  def change
    remove_column :account_voip_settings, :whatsapp_route_enabled, :boolean, null: false, default: false
  end
end
