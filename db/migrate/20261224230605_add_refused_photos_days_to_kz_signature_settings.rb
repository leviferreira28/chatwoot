# KzSign: for how many days the photos the identity check refused stay attached to the team's
# private note (they are removed sooner when the contract is signed or canceled)
class AddRefusedPhotosDaysToKzSignatureSettings < ActiveRecord::Migration[7.1]
  def change
    add_column :kz_signature_settings, :refused_photos_days, :integer, default: 7, null: false
  end
end
