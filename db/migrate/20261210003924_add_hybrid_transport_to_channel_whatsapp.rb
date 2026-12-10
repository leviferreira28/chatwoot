class AddHybridTransportToChannelWhatsapp < ActiveRecord::Migration[7.1]
  def change
    add_reference :channel_whatsapp, :hybrid_transport_inbox, index: true
  end
end
