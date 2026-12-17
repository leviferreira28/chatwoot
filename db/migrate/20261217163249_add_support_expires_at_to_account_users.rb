# KzNet support access: a Super Admin enters a tenant as a temporary administrator until then
class AddSupportExpiresAtToAccountUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :account_users, :support_expires_at, :datetime
  end
end
