# An administrator inactivated the inbox: nobody sends from it (history stays), and a WhatsApp
# QR session is paused keeping its keys, so reactivating needs no QR code
class AddInactiveAtToInboxes < ActiveRecord::Migration[7.1]
  def change
    add_column :inboxes, :inactive_at, :datetime
  end
end
