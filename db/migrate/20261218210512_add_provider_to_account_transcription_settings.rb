class AddProviderToAccountTranscriptionSettings < ActiveRecord::Migration[7.1]
  def change
    add_column :account_transcription_settings, :provider, :string, default: 'groq', null: false
    add_column :account_transcription_settings, :base_url, :string
  end
end
