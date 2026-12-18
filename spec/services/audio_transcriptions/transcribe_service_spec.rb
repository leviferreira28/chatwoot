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
  let(:groq_url) { 'https://api.groq.com/openai/v1/audio/transcriptions' }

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

  context 'with OpenAI' do
    let(:openai_url) { 'https://api.openai.com/v1/audio/transcriptions' }

    before do
      account.transcription_setting.update!(provider: 'openai', model: 'gpt-transcribe', api_key: 'sk_test')
      stub_request(:post, openai_url).to_return(status: 200, body: { text: 'Boa tarde', languages: [{ code: 'pt' }] }.to_json,
                                                headers: { 'Content-Type' => 'application/json' })
    end

    it 'sends gpt-transcribe the language as a list and saves the text' do
      described_class.new(attachment: attachment).perform

      expect(attachment.reload.meta['transcribed_text']).to eq('Boa tarde')
      expect(a_request(:post, openai_url).with do |request|
        request.headers['Authorization'] == 'Bearer sk_test' && request.body.include?(%(name="languages[]"\r\n\r\npt\r\n)) &&
          request.body.exclude?('name="temperature"')
      end).to have_been_made
    end
  end

  context 'with a server compatible with OpenAI' do
    it 'sends the audio to the address the account gave' do
      account.transcription_setting.update!(provider: 'openai_compatible', base_url: 'https://whisper.kznet.test/v1/', model: 'large-v3',
                                            api_key: 'local')
      url = 'https://whisper.kznet.test/v1/audio/transcriptions'
      stub_request(:post, url).to_return(status: 200, body: { text: 'Oi' }.to_json, headers: { 'Content-Type' => 'application/json' })

      described_class.new(attachment: attachment).perform

      expect(attachment.reload.meta['transcribed_text']).to eq('Oi')
    end
  end

  context 'with ElevenLabs' do
    let(:elevenlabs_url) { AudioTranscriptions::ElevenlabsClient::URL }

    before { account.transcription_setting.update!(provider: 'elevenlabs', model: 'scribe_v2', api_key: 'xi_test') }

    it 'sends the audio with the account key and saves the text' do
      stub_request(:post, elevenlabs_url).to_return(status: 200, body: { text: ' Minha fatura ' }.to_json,
                                                    headers: { 'Content-Type' => 'application/json' })

      described_class.new(attachment: attachment).perform

      expect(attachment.reload.meta['transcribed_text']).to eq('Minha fatura')
      expect(a_request(:post, elevenlabs_url).with do |request|
        request.headers['Xi-Api-Key'] == 'xi_test' && request.body.include?(%(name="model_id"\r\n\r\nscribe_v2\r\n))
      end).to have_been_made
    end

    it 'raises on an ElevenLabs error so the job can retry' do
      stub_request(:post, elevenlabs_url).to_return(status: 401, body: '{"detail":"invalid key"}')

      expect { described_class.new(attachment: attachment).perform }.to raise_error(AudioTranscriptions::ClientError)
    end
  end

  it 'raises on a GroqCloud error so the job can retry' do
    stub_request(:post, groq_url).to_return(status: 401, body: '{"error":"invalid key"}')

    expect { described_class.new(attachment: attachment).perform }.to raise_error(AudioTranscriptions::ClientError)
  end
end
