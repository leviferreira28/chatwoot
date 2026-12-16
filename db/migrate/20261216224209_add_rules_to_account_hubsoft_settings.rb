# Adjustable HubSoft rules of the account (Settings › Integrations › HubSoft), such as the
# most days of a payment promise
class AddRulesToAccountHubsoftSettings < ActiveRecord::Migration[7.1]
  def change
    add_column :account_hubsoft_settings, :rules, :jsonb, default: {}, null: false
  end
end
