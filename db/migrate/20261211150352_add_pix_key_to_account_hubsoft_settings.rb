class AddPixKeyToAccountHubsoftSettings < ActiveRecord::Migration[7.1]
  def change
    # The official WhatsApp API asks for the receiver's PIX key next to the copy-and-paste code
    add_column :account_hubsoft_settings, :pix_key, :string
    add_column :account_hubsoft_settings, :pix_key_type, :string
  end
end
