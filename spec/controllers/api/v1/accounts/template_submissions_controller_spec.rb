require 'rails_helper'

RSpec.describe 'Template submissions API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:channel) do
    create(:channel_whatsapp, account: account, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false)
  end
  let(:inbox) { channel.inbox }
  let(:url) { "/api/v1/accounts/#{account.id}/template_submissions" }
  let(:json) { { 'Content-Type' => 'application/json' } }
  let(:templates_url) { %r{graph\.facebook\.com/v\d+\.0/123456789/message_templates} }
  let(:form) do
    { name: 'aviso_manutencao', category: 'UTILITY', language: 'pt_BR', header_format: 'TEXT', header_text: 'Manutenção na rede',
      body: 'Olá {{1}}, haverá manutenção no seu bairro em {{2}}. Obrigado pela compreensão.', body_examples: ['Maria', '20/12 às 2h'],
      footer: 'KzNet', buttons: [{ type: 'QUICK_REPLY', text: 'Entendi' }, { type: 'URL', text: 'Ver status', url: 'https://kznet.com.br/status' }] }
  end

  before do
    stub_request(:get, templates_url).to_return(status: 200, body: { data: [] }.to_json, headers: json)
  end

  it 'sends the template to Meta with the components Meta takes and follows it as pending' do
    creation = stub_request(:post, templates_url).with do |request|
      body = JSON.parse(request.body)
      components = body['components'].index_by { |component| component['type'] }
      body['name'] == 'aviso_manutencao' && body['category'] == 'UTILITY' &&
        components['BODY']['example'] == { 'body_text' => [['Maria', '20/12 às 2h']] } &&
        components['HEADER'] == { 'type' => 'HEADER', 'format' => 'TEXT', 'text' => 'Manutenção na rede' } &&
        components['BUTTONS']['buttons'].pluck('type') == %w[QUICK_REPLY URL]
    end.to_return(status: 200, body: { id: '987', status: 'PENDING', category: 'UTILITY' }.to_json, headers: json)

    post url, params: { inbox_id: inbox.id, form: form }, headers: admin.create_new_auth_token, as: :json

    expect(creation).to have_been_requested
    expect(response.parsed_body).to include('name' => 'aviso_manutencao', 'status' => 'PENDING', 'user_name' => admin.available_name)
    expect(account.template_submissions.last).to have_attributes(meta_template_id: '987', user_id: admin.id)
  end

  it 'refuses what Meta would reject before sending, and only administrators may create' do
    post url, params: { inbox_id: inbox.id, form: form.merge(body: 'Olá, sua fatura vence em {{1}}') },
              headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.parsed_body['message']).to include('fim do texto').or include('end of the text')
    expect(a_request(:post, templates_url)).not_to have_been_made

    post url, params: { inbox_id: inbox.id, form: form }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it "shows Meta's reason when it refuses the template" do
    stub_request(:post, templates_url)
      .to_return(status: 400, body: { error: { message: 'Invalid parameter', error_user_msg: 'Já existe um modelo com esse nome' } }.to_json,
                 headers: json)

    post url, params: { inbox_id: inbox.id, form: form }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['message']).to include('Já existe um modelo com esse nome')
    expect(account.template_submissions.count).to eq(0)
  end

  it 'writes a draft with the AI credential linked to template writing' do
    credential = create(:credential, account: account, provider: 'openai', api_key: 'sk-test-123456')
    account.ai_feature_settings.create!(feature: 'template_writer', credential: credential, model: 'gpt-4.1-mini')
    draft = { name: 'aviso_manutencao', category: 'UTILITY', body: 'Olá {{1}}, manutenção amanhã.', body_examples: ['Maria'],
              notes: 'Aviso de serviço' }
    stub_request(:post, 'https://api.openai.com/v1/chat/completions')
      .to_return(status: 200, body: { choices: [{ message: { content: "```json\n#{draft.to_json}\n```" } }] }.to_json, headers: json)

    post "#{url}/draft", params: { description: 'aviso de manutenção' }, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('name' => 'aviso_manutencao', 'category' => 'UTILITY', 'notes' => 'Aviso de serviço')
  end

  it 'tells the creator when Meta approves or rejects, and deletes templates' do
    submission = account.template_submissions.create!(inbox: inbox, user: admin, name: 'aviso_manutencao', language: 'pt_BR',
                                                       category: 'UTILITY', status: 'PENDING')
    stub_request(:get, templates_url).with(query: hash_including(name: 'aviso_manutencao'))
                                     .to_return(status: 200, headers: json, body: {
                                       data: [{ name: 'aviso_manutencao', language: 'pt_BR', status: 'REJECTED',
                                                rejected_reason: 'INVALID_FORMAT', category: 'UTILITY' }]
                                     }.to_json)

    expect { Whatsapp::TemplateStatusPollJob.perform_now }
      .to have_enqueued_job(ActionCableBroadcastJob).with([admin.pubsub_token], 'template.status_changed', hash_including(status: 'REJECTED'))
    expect(submission.reload).to have_attributes(status: 'REJECTED', rejected_reason: 'INVALID_FORMAT')

    removal = stub_request(:delete, templates_url).with(query: { name: 'aviso_manutencao' }).to_return(status: 200, body: '{}', headers: json)
    post "#{url}/remove", params: { inbox_id: inbox.id, name: 'aviso_manutencao' }, headers: admin.create_new_auth_token, as: :json
    expect(removal).to have_been_requested
    expect(account.template_submissions.count).to eq(0)
  end
end
