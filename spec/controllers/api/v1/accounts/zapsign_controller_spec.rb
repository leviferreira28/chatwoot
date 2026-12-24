require 'rails_helper'

RSpec.describe 'ZapSign API', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/zapsign/templates/tpl-scm" }
  let(:inputs) do
    [{ 'variable' => '{{versao_contrato_scm}}', 'label' => 'Versão', 'order' => 2 },
     { 'variable' => '{{nome_cliente}}', 'label' => '', 'order' => 1 }]
  end
  let(:client) { instance_double(Zapsign::Client, template: { 'token' => 'tpl-scm', 'name' => 'Termo SCM', 'inputs' => inputs }) }

  before do
    allow(Zapsign::Client).to receive(:for).and_return(client)
    AgentToolSetting.for(account).update!(config: { 'contratos' => {
                                            'scm' => { 'modelo' => 'tpl-scm', 'fixos' => { '{{versao_contrato_scm}}' => 'SCM-2024.12' } }
                                          } })
  end

  it 'gives a model fields without a conversation, for the Tools screen' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['fields']).to eq([{ 'variable' => '{{nome_cliente}}', 'label' => 'nome_cliente' },
                                                  { 'variable' => '{{versao_contrato_scm}}', 'label' => 'Versão' }])
  end

  it 'fills a model fields for a conversation, the fixed values included' do
    contact = create(:contact, account: account, name: 'Maria Silva')
    conversation = create(:conversation, account: account, contact: contact)
    create(:inbox_member, user: agent, inbox: conversation.inbox)

    get url, params: { conversation_id: conversation.display_id }, headers: agent.create_new_auth_token, as: :json

    values = response.parsed_body['fields'].to_h { |field| [field['variable'], field['value']] }
    expect(values).to eq('{{nome_cliente}}' => 'Maria Silva', '{{versao_contrato_scm}}' => 'SCM-2024.12')
  end

  it 'cancels a document still waiting: ZapSign deletes it and the link stops' do
    conversation = create(:conversation, account: account)
    create(:inbox_member, user: agent, inbox: conversation.inbox)
    document = ZapsignDocument.create!(account: account, conversation: conversation, doc_token: 'doc-1', template_token: 'tpl-scm',
                                       name: 'Termo SCM', sent_by: agent.available_name, sent_by_user_id: agent.id)
    allow(client).to receive(:delete_document)

    post "/api/v1/accounts/#{account.id}/zapsign/#{document.id}/cancel", params: { reason: 'Dados errados' },
                                                                          headers: agent.create_new_auth_token, as: :json

    expect(client).to have_received(:delete_document).with('doc-1')
    expect(response.parsed_body).to include('status' => 'canceled')
    expect(conversation.messages.activity.last.content).to include('Termo SCM', 'Dados errados', 'ZapSign')
  end
end
