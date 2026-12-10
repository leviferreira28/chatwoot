# The QR code WhatsApp inboxes now run on more than one engine (Evolution Go, Evolution
# API), so their tables lose the Evolution Go name and say which engine each row uses.
class GeneralizeWhatsappQr < ActiveRecord::Migration[7.1]
  def change
    rename_table :evolution_go_connections, :whatsapp_qr_connections
    add_column :whatsapp_qr_connections, :provider, :string, null: false, default: 'evolution_go'

    rename_table :evolution_go_settings, :whatsapp_qr_servers
    add_column :whatsapp_qr_servers, :provider, :string, null: false, default: 'evolution_go'
    add_index :whatsapp_qr_servers, :provider, unique: true
  end
end
