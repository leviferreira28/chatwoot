class CreateAccountTranscriptionSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :account_transcription_settings do |t|
      t.references :account, null: false, index: { unique: true }
      t.boolean :enabled, null: false, default: false
      t.boolean :transcribe_incoming, null: false, default: true
      t.boolean :transcribe_outgoing, null: false, default: false
      t.text :api_key
      t.string :language, null: false, default: 'pt'
      t.string :model, null: false, default: 'whisper-large-v3'
      t.timestamps
    end
  end
end
