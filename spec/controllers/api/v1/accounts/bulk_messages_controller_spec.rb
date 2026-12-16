require 'rails_helper'

RSpec.describe 'Bulk messages API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:url) { "/api/v1/accounts/#{account.id}/bulk_messages" }
  let!(:mine) { create(:conversation, account: account, inbox: inbox, assignee: agent, status: :open) }
  let!(:colleague_conversation) { create(:conversation, account: account, inbox: inbox, assignee: admin, status: :open) }

  before do
    create(:inbox_member, inbox: inbox, user: agent)
    create(:inbox_member, inbox: inbox, user: admin)
    create(:conversation, account: account, inbox: inbox, assignee: agent, status: :resolved)
  end

  it 'reaches only the conversations in progress of the agent' do
    post "#{url}/preview", params: { filters: { assignee: 'all' } }, headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('total' => 1, 'reachable' => 1, 'outside_window' => 0)
  end

  it 'reaches the conversations selected in the list, including a colleague one the agent sees' do
    post "#{url}/preview", params: { filters: { ids: [mine.display_id, colleague_conversation.display_id] } },
                           headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body['total']).to eq(2)
  end

  it "reaches a folder's conversations the agent sees, and refuses a folder that is not theirs" do
    folder = create(:conversation_folder, account: account, user: agent)
    folder.items.create!(conversation: mine)
    folder.items.create!(conversation: colleague_conversation)

    post "#{url}/preview", params: { filters: { folder_id: folder.id } }, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body['total']).to eq(2)

    other = create(:conversation_folder, account: account, user: admin)
    post "#{url}/preview", params: { filters: { folder_id: other.id } }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'lets administrators reach everyone and filter by pending return' do
    colleague_conversation.flag_callback!(note: 'Enviar orçamento', user: admin)

    post "#{url}/preview", params: { filters: { assignee: 'all' } }, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['total']).to eq(2)

    post "#{url}/preview", params: { filters: { assignee: 'all', callback: true } }, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body['total']).to eq(1)
  end

  it 'sends the message spaced out, with the placeholders filled for each conversation' do
    mine.contact.update!(name: 'Maria Souza')

    perform_enqueued_jobs do
      post url, params: { content: '{saudacao}, {nome_cliente}! Protocolo {protocolo}.' }, headers: agent.create_new_auth_token, as: :json
    end

    expect(response.parsed_body).to eq('queued' => 1)
    sent = mine.messages.outgoing.last.content
    expect(sent).to match(/\A(Good morning|Good afternoon|Good evening), Maria! Protocolo \d{8}#{mine.display_id.to_s.rjust(8, '0')}\.\z/)
    expect(colleague_conversation.messages.outgoing).to be_empty
  end

  it 'rejects an empty message' do
    post url, params: { content: ' ' }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
  end
end
