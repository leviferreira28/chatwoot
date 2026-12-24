# KzSign: what the customer goes through for a contract sent as a ready PDF (no model), chosen
# by the administrator in Integração › KzSign like a model's options
class AddOptionsToKzSignatureSettings < ActiveRecord::Migration[7.1]
  def change
    add_column :kz_signature_settings, :pdf_options, :jsonb, default: {}, null: false
  end
end
