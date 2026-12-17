# When a connected WhatsApp QR session dropped by itself (not logged out by an administrator),
# so KzChat warns the people of that inbox until it is connected again
class AddLostAtToWhatsappQrConnections < ActiveRecord::Migration[7.1]
  def change
    add_column :whatsapp_qr_connections, :lost_at, :datetime
  end
end
