require 'rails_helper'

RSpec.describe 'Conversation migration between inboxes of the same number API', type: :request do
  include_context 'with WhatsApp QR encryption'

  let(:connection) { create(:whatsapp_qr_connection, provider: 'zapo', phone_number: '557591375419') }
  let(:source) { connection.inbox }
  let(:account) { source.account }
  let(:official) do
    create(:channel_whatsapp, account: account, phone_number: '+5575991375419', provider: 'whatsapp_cloud',
                              sync_templates: false, validate_provider_config: false).inbox
  end
  let(:other_number) do
    create(:channel_whatsapp, account: account, phone_number: '+5575988887777', provider: 'whatsapp_cloud',
                              sync_templates: false, validate_provider_config: false).inbox
  end
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }

  def conversation_in(inbox, phone, status: :open)
    contact = create(:contact, account: account, phone_number: "+#{phone}")
    contact_inbox = create(:contact_inbox, contact: contact, inbox: inbox, source_id: phone)
    create(:conversation, account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox, status: status)
  end

  it 'treats the official and the QR Code inbox of one number as the same line, with or without the ninth digit' do
    expect(source.whatsapp_line).to eq(official.whatsapp_line)
    expect(source.migration_targets).to contain_exactly(official)
  end

  it 'moves the open and pending conversations of a channel with their history and keeps the resolved ones' do
    open_conversation = conversation_in(source, '5575911112222')
    pending_conversation = conversation_in(source, '5575933334444', status: :pending)
    resolved_conversation = conversation_in(source, '5575955556666', status: :resolved)
    message = create(:message, conversation: open_conversation, account: account, inbox: source)

    headers = admin.create_new_auth_token
    params = { target_inbox_id: official.id }
    perform_enqueued_jobs(only: Inboxes::ConversationMigrationJob) do
      post "/api/v1/accounts/#{account.id}/inboxes/#{source.id}/conversation_migration", params: params, headers: headers, as: :json
    end

    expect(response.parsed_body['count']).to eq(2)
    expect(open_conversation.reload.inbox).to eq(official)
    expect(pending_conversation.reload.inbox).to eq(official)
    expect(resolved_conversation.reload.inbox).to eq(source)
    expect(message.reload.inbox_id).to eq(official.id)
    expect(open_conversation.contact_inbox.inbox).to eq(official)
  end

  it 'refuses a channel of another number and agents' do
    url = "/api/v1/accounts/#{account.id}/inboxes/#{source.id}/conversation_migration"
    post url, params: { target_inbox_id: other_number.id }, headers: admin.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unprocessable_entity)

    post url, params: { target_inbox_id: official.id }, headers: agent.create_new_auth_token, as: :json
    expect(response).to have_http_status(:unauthorized)
  end

  it 'moves selected conversations and skips a contact that already has an open conversation in the destination' do
    movable = conversation_in(source, '5575911112222')
    busy = conversation_in(source, '5575933334444')
    create(:conversation, account: account, inbox: official, contact: busy.contact,
                          contact_inbox: create(:contact_inbox, contact: busy.contact, inbox: official, source_id: '5575933334444'))

    post "/api/v1/accounts/#{account.id}/conversation_migrations",
         params: { conversation_ids: [movable.display_id, busy.display_id], target_inbox_id: official.id },
         headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('moved' => 1, 'skipped' => 1)
    expect(movable.reload.inbox).to eq(official)
    expect(busy.reload.inbox).to eq(source)
  end
end
