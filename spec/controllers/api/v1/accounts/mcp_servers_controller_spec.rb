require 'rails_helper'

RSpec.describe 'MCP servers API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:token) { create(:credential, account: account, provider: 'token', api_key: 'n8n-secret-123') }
  let(:url) { 'https://n8n.kznet.com.br/mcp/atendimento' }

  def rpc_answer(result)
    { status: 200, body: { jsonrpc: '2.0', id: 1, result: result }.to_json,
      headers: { 'Content-Type' => 'application/json', 'Mcp-Session-Id' => 'sessao-1' } }
  end

  it "reads the server's tools with the credential in its header, all on for a new server" do
    tools = [{ name: 'consultar_os', description: 'Ordens de serviço', inputSchema: { type: 'object' } }]
    stub_request(:post, url).with(headers: { 'X-N8N-Key' => 'n8n-secret-123' })
                            .to_return(rpc_answer({ protocolVersion: '2025-06-18' }), { status: 202, body: '' }, rpc_answer({ tools: tools }))

    post "/api/v1/accounts/#{account.id}/mcp_servers",
         params: { mcp_server: { name: 'n8n', url: url, auth_header: 'X-N8N-Key', credential_id: token.id } },
         headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('enabled_tools' => ['consultar_os'], 'last_error' => nil)
    expect(response.parsed_body['tools']).to eq([{ 'name' => 'consultar_os', 'description' => 'Ordens de serviço' }])
    expect(response.body).not_to include('n8n-secret-123')
  end

  it 'keeps the server and shows why when it cannot be reached' do
    stub_request(:post, url).to_return(status: 401, body: 'Unauthorized')

    post "/api/v1/accounts/#{account.id}/mcp_servers", params: { mcp_server: { name: 'n8n', url: url } },
                                                       headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body['last_error']).to include('401')
  end
end
