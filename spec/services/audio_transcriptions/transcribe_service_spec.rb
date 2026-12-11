require 'rails_helper'

RSpec.describe AudioTranscriptions::TranscribeService do
  include_context 'with WhatsApp QR encryption'

  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:message_type) { :incoming }
  let(:message) { create(:message, account: account, conversation: conversation, message_type: message_type) }
  let(:attachment) do
    message.attachments.create!(account_id: account.id, file_type: :audio, file: fixture_file_upload('public/audio/widget/ding.mp3'))
  end
  let(:groq_url) { AudioTranscriptions::GroqClient::URL }

  before do
    create(:account_transcription_setting, account: account)
    stub_request(:post, groq_url).to_return(status: 200, body: { text: ' Olá, minha internet caiu. ' }.to_json,
                                            headers: { 'Content-Type' => 'application/json' })
  end

  it 'saves the text of a customer audio under the attachment' do
    described_class.new(attachment: attachment).perform

    expect(attachment.reload.meta['transcribed_text']).to eq('Olá, minha internet caiu.')
    expect(a_request(:post, groq_url).with(headers: { 'Authorization' => 'Bearer gsk_test' })).to have_been_made
  end

  # Regression: HTTParty 0.24 left out the blank line after each text field header and
  # Groq answered 400 "malformed MIME header: missing colon"
  it 'sends each form field with a blank line between its header and its value' do
    described_class.new(attachment: attachment).perform

    expect(a_request(:post, groq_url).with do |request|
      request.body.include?(%(name="model"\r\n\r\nwhisper-large-v3\r\n)) && request.body.include?(%(filename="))
    end).to have_been_made
  end

  context 'when the audio is from an agent' do
    let(:message_type) { :outgoing }

    it 'skips it while agent audios are off' do
      described_class.new(attachment: attachment).perform

      expect(a_request(:post, groq_url)).not_to have_been_made
    end

    it 'transcribes it once agent audios are on' do
      account.transcription_setting.update!(transcribe_outgoing: true)

      described_class.new(attachment: attachment).perform

      expect(attachment.reload.meta['transcribed_text']).to eq('Olá, minha internet caiu.')
    end
  end

  it 'does nothing when transcription is off' do
    account.transcription_setting.update!(enabled: false)

    described_class.new(attachment: attachment).perform

    expect(a_request(:post, groq_url)).not_to have_been_made
  end

  it 'raises on a GroqCloud error so the job can retry' do
    stub_request(:post, groq_url).to_return(status: 401, body: '{"error":"invalid key"}')

    expect { described_class.new(attachment: attachment).perform }.to raise_error(AudioTranscriptions::GroqClient::Error)
  end
end
