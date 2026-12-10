require 'rails_helper'

RSpec.describe AudioTranscriptions::TranscribeJob do
  include_context 'with WhatsApp QR encryption'

  let(:account) { create(:account) }
  let(:message) { create(:message, account: account) }

  def create_audio
    message.attachments.create!(account_id: account.id, file_type: :audio, file: fixture_file_upload('public/audio/widget/ding.mp3'))
  end

  it 'is enqueued for a new audio when the account turned transcription on' do
    create(:account_transcription_setting, account: account)

    expect { create_audio }.to have_enqueued_job(described_class).on_queue('low')
  end

  it 'is not enqueued when the account has no transcription' do
    expect { create_audio }.not_to have_enqueued_job(described_class)
  end
end
