require 'rails_helper'

RSpec.describe MediaAnalysis::AnalyzeService do
  let(:account) { create(:account) }
  let(:conversation) { create(:conversation, account: account) }
  let(:credential) { create(:credential, account: account, provider: 'gemini') }
  let(:gemini) { 'https://generativelanguage.googleapis.com/v1beta/models/gemini-flash:generateContent' }

  def customer_file(path, content_type, message_type: :incoming)
    message = create(:message, account: account, inbox: conversation.inbox, conversation: conversation, message_type: message_type)
    file_type = content_type.start_with?('image/') ? :image : :file
    attachment = message.attachments.new(account_id: account.id, file_type: file_type)
    attachment.file.attach(io: Rails.root.join(path).open, filename: File.basename(path), content_type: content_type)
    attachment.save!
    attachment
  end

  def gemini_says(text)
    stub_request(:post, gemini).to_return(status: 200, headers: { 'Content-Type' => 'application/json' },
                                          body: { candidates: [{ content: { parts: [{ text: text }] } }] }.to_json)
  end

  before do
    account.ai_feature_settings.create!(feature: 'media_analysis', credential: credential, model: 'models/gemini-flash')
  end

  it "keeps what Gemini saw in the customer's image" do
    request = gemini_says('Analisei a imagem fornecida e identifiquei que ela contém um comprovante de PIX de R$ 60,00.')
    attachment = customer_file('spec/assets/sample.png', 'image/png')

    described_class.new(attachment: attachment).perform

    expect(request).to have_been_made
    expect(attachment.reload.meta['ai_description']).to include('comprovante de PIX')
  end

  it 'turns the PDF answer into text' do
    gemini_says({ titulo: 'Fatura', resumo: 'Fatura de dezembro', dados_principais: ['Valor: R$ 60,00'], tipo_documento: 'Boleto' }.to_json)
    attachment = customer_file('spec/assets/sample.pdf', 'application/pdf')

    described_class.new(attachment: attachment).perform

    expect(attachment.reload.meta['ai_description']).to eq("Boleto: Fatura\nFatura de dezembro\n- Valor: R$ 60,00")
  end

  it 'leaves the files of the team and the turned-off kinds alone' do
    account.ai_feature_settings.find_by(feature: 'media_analysis').update!(settings: { 'media_types' => %w[pdf video] })

    expect(described_class.new(attachment: customer_file('spec/assets/sample.png', 'image/png')).pending?).to be(false)
    expect(described_class.new(attachment: customer_file('spec/assets/sample.pdf', 'application/pdf', message_type: :outgoing)).pending?)
      .to be(false)
  end

  it 'uses the reserve when the main credential fails and warns the administrators' do
    reserve = create(:credential, account: account, provider: 'gemini')
    setting = account.ai_feature_settings.find_by(feature: 'media_analysis')
    setting.update!(settings: { 'fallback' => { 'credential_id' => reserve.id, 'model' => 'gemini-lite' } })
    stub_request(:post, gemini).to_return(status: 429, body: { error: { message: 'quota' } }.to_json)
    reserve_request = stub_request(:post, gemini.sub('gemini-flash', 'gemini-lite'))
                      .to_return(status: 200, headers: { 'Content-Type' => 'application/json' },
                                 body: { candidates: [{ content: { parts: [{ text: 'Luzes do roteador acesas' }] } }] }.to_json)
    attachment = customer_file('spec/assets/sample.png', 'image/png')
    Redis::Alfred.delete(format(AiFeatures::FailureAlert::EMAIL_KEY, id: setting.id))

    expect { described_class.new(attachment: attachment).perform }.to have_enqueued_job(ActionMailer::MailDeliveryJob)

    expect(reserve_request).to have_been_made
    expect(attachment.reload.meta['ai_description']).to eq('Luzes do roteador acesas')
    expect(setting.reload.settings['last_failure']).to include('model' => 'models/gemini-flash', 'reserve' => true)
  end

  context 'with OpenAI as the main credential' do
    let(:openai) { create(:credential, account: account, provider: 'openai', api_key: 'sk-test-123456') }

    before do
      account.ai_feature_settings.find_by(feature: 'media_analysis').update!(credential: openai, model: 'gpt-4.1-mini')
    end

    it 'describes an image with OpenAI' do
      request = stub_request(:post, 'https://api.openai.com/v1/chat/completions')
                .with(body: a_string_including('image_url', 'data:image/png;base64,'))
                .to_return(status: 200, headers: { 'Content-Type' => 'application/json' },
                           body: { choices: [{ message: { content: 'Comprovante de PIX de R$ 60,00' } }] }.to_json)
      attachment = customer_file('spec/assets/sample.png', 'image/png')

      described_class.new(attachment: attachment).perform

      expect(request).to have_been_made
      expect(attachment.reload.meta['ai_description']).to eq('Comprovante de PIX de R$ 60,00')
    end

    it 'leaves a video for a Gemini reserve and does not wait for it without one' do
      attachment = customer_file('spec/assets/sample.png', 'image/png')
      allow(described_class).to receive(:kind_of).and_return('video')

      expect(described_class.new(attachment: attachment).pending?).to be(false)

      setting = account.ai_feature_settings.find_by(feature: 'media_analysis')
      setting.update!(settings: { 'fallback' => { 'credential_id' => credential.id, 'model' => 'models/gemini-flash' } })
      request = gemini_says('Vídeo das luzes do roteador')

      described_class.new(attachment: attachment.reload).perform

      expect(request).to have_been_made
      expect(WebMock).not_to have_requested(:post, 'https://api.openai.com/v1/chat/completions')
    end
  end
end
