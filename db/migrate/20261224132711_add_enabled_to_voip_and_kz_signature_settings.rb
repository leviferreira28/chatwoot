# Integração: the phone system and KzSign can be turned off without erasing what was saved
# (HubSoft, transcription and the copilot already could)
class AddEnabledToVoipAndKzSignatureSettings < ActiveRecord::Migration[7.1]
  def change
    add_column :account_voip_settings, :enabled, :boolean, default: true, null: false
    add_column :kz_signature_settings, :enabled, :boolean, default: true, null: false
  end
end
