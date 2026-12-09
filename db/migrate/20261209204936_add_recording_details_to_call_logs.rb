class AddRecordingDetailsToCallLogs < ActiveRecord::Migration[7.1]
  def change
    change_table :call_logs, bulk: true do |t|
      t.string :provider_call_id
      t.text :transcription
    end
  end
end
