require 'rails_helper'

RSpec.describe 'Conversation tools', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account, channel: build(:channel_api, account: account), name: 'Comercial') }
  let(:other_inbox) { create(:inbox, account: account, channel: build(:channel_api, account: account), name: 'Suporte') }
  let(:contact) { create(:contact, :with_phone_number, account: account) }
  let(:contact_inbox) { create(:contact_inbox, contact: contact, inbox: inbox) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact, contact_inbox: contact_inbox) }
  let(:base_url) { "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}" }

  before { create(:inbox_member, user: agent, inbox: inbox) }

  describe 'inbox transfer' do
    it 'moves the conversation and its history to the other inbox' do
      message = create(:message, conversation: conversation, account: account, inbox: inbox)

      post "#{base_url}/inbox_transfer", params: { inbox_id: other_inbox.id }, headers: admin.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      expect(conversation.reload.inbox).to eq(other_inbox)
      expect(conversation.contact_inbox.inbox).to eq(other_inbox)
      expect(message.reload.inbox_id).to eq(other_inbox.id)
      expect(conversation.messages.activity.last.content).to include('Comercial', 'Suporte')
    end

    it 'refuses an inbox the agent does not belong to' do
      post "#{base_url}/inbox_transfer", params: { inbox_id: other_inbox.id }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(conversation.reload.inbox).to eq(inbox)
    end
  end

  describe 'scheduled messages' do
    it 'schedules, lists and cancels a message' do
      post "#{base_url}/scheduled_messages", params: { content: 'Bom dia!', send_at: 1.hour.from_now.iso8601 },
                                             headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:ok)
      scheduled_id = response.parsed_body['id']

      get "#{base_url}/scheduled_messages", headers: agent.create_new_auth_token, as: :json
      expect(response.parsed_body.pluck('content')).to eq(['Bom dia!'])

      delete "#{base_url}/scheduled_messages/#{scheduled_id}", headers: agent.create_new_auth_token, as: :json
      expect(ScheduledMessage.find(scheduled_id)).to be_cancelled
    end

    it 'rejects a time in the past' do
      post "#{base_url}/scheduled_messages", params: { content: 'Oi', send_at: 1.minute.ago.iso8601 },
                                             headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'forward' do
    it 'copies the chosen messages to the other contact' do
      message = create(:message, conversation: conversation, account: account, inbox: inbox, content: 'Segue o boleto')
      other_contact = create(:contact, :with_phone_number, account: account)

      post "#{base_url}/forward", params: { message_ids: [message.id], contact_ids: [other_contact.id] },
                                  headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      target = account.conversations.find_by(display_id: response.parsed_body['conversation_ids'].first)
      expect(target.contact).to eq(other_contact)
      expect(target.messages.outgoing.last.content).to eq('Segue o boleto')
    end
  end

  describe 'AI log' do
    it 'stores the steps the flow sends and lists them' do
      post "#{base_url}/ai_logs", params: { kind: 'tool', title: 'Consultou fatura', details: { cpf: '***' } },
                                  headers: admin.create_new_auth_token, as: :json
      expect(response).to have_http_status(:ok)

      get "#{base_url}/ai_logs", headers: agent.create_new_auth_token, as: :json
      expect(response.parsed_body.first).to include('kind' => 'tool', 'title' => 'Consultou fatura', 'details' => { 'cpf' => '***' })
    end
  end

  describe 'quick conversation' do
    include_context 'with WhatsApp QR encryption'

    let(:url) { "/api/v1/accounts/#{account.id}/quick_conversations" }

    it 'creates the contact and opens a conversation from the number' do
      post url, params: { inbox_id: inbox.id, phone_number: '+55 (77) 99999-1234', name: 'Maria' },
                headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      created = account.conversations.find_by(display_id: response.parsed_body['id'])
      expect(created.contact).to have_attributes(name: 'Maria', phone_number: '+5577999991234')
      expect(created.assignee).to eq(agent)
    end

    it 'leaves the new conversation waiting in the team queue, with the first message' do
      team = create(:team, account: account)
      create(:team_member, team: team, user: agent)
      post url, params: { inbox_id: inbox.id, phone_number: '+5577999991234', status: 'pending', team_id: team.id, message: 'Olá!' },
                headers: agent.create_new_auth_token, as: :json

      created = account.conversations.find_by(display_id: response.parsed_body['id'])
      expect(created).to have_attributes(status: 'pending', assignee_id: nil, team_id: team.id)
      expect(created.messages.outgoing.last.content).to eq('Olá!')
    end

    it 'asks for the team when the agent belongs to one' do
      create(:team_member, team: create(:team, account: account), user: agent)

      post url, params: { inbox_id: inbox.id, phone_number: '+5577999991234' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(account.conversations.count).to eq(0)
    end

    it 'does not let an agent start a conversation in a team they are not part of' do
      other_team = create(:team, account: account)

      post url, params: { inbox_id: inbox.id, phone_number: '+5577999991234', team_id: other_team.id },
                headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:not_found)
      expect(account.conversations.where(team: other_team)).to be_empty
    end

    it 'saves a number typed with the ninth digit as WhatsApp knows it when the filter is on' do
      account.update!(whatsapp_strip_ninth_digit: true)

      post url, params: { inbox_id: inbox.id, phone_number: '+55 75 99251-1474' }, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['phone_number']).to eq('+557592511474')
      expect(account.contacts.find_by(phone_number: '+557592511474')).to be_present
    end

    it 'does not start conversations on the unofficial session of hybrid mode' do
      transport = create(:whatsapp_qr_connection, inbox: create(:channel_api, account: account, webhook_url: nil).inbox)
      official = create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
      official.assign_hybrid_transport!(transport.inbox)
      create(:inbox_member, user: agent, inbox: transport.inbox)

      post url, params: { inbox_id: transport.inbox_id, phone_number: '+5577999991234' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'does not start a conversation with a number that has no WhatsApp, on a QR code inbox' do
      qr = create(:whatsapp_qr_connection, inbox: create(:channel_api, account: account, webhook_url: nil).inbox)
      create(:inbox_member, user: agent, inbox: qr.inbox)
      allow(WhatsappQr::Client).to receive(:for).and_return(instance_double(WhatsappQr::ZapoClient, on_whatsapp?: false))

      post url, params: { inbox_id: qr.inbox_id, phone_number: '+5577999991234' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.parsed_body['error']).to include('WhatsApp')
      expect(account.conversations.count).to eq(0)
    end

    it 'reuses the open conversation of a known number' do
      conversation

      post url, params: { inbox_id: inbox.id, phone_number: contact.phone_number }, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['id']).to eq(conversation.display_id)
    end

    it 'tells who is serving a number another agent has' do
      colleague = create(:user, account: account, role: :agent, name: 'Ana')
      conversation.update!(assignee: colleague)

      post url, params: { inbox_id: inbox.id, phone_number: contact.phone_number }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body).to include('conversation_id' => conversation.display_id)
      expect(response.parsed_body['assignee']).to include('id' => colleague.id)
      expect(response.parsed_body['error']).to include(colleague.available_name)
    end

    it 'rejects a short number' do
      post url, params: { inbox_id: inbox.id, phone_number: '1234' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'message marks' do
    let(:message) { create(:message, conversation: conversation, account: account, inbox: inbox) }

    it 'pins a message at the top and stars it for everyone' do
      post "#{base_url}/message_marks", params: { message_id: message.id, kind: 'pin' }, headers: agent.create_new_auth_token, as: :json
      post "#{base_url}/message_marks", params: { message_id: message.id, kind: 'star' }, headers: agent.create_new_auth_token, as: :json

      expect(conversation.reload.additional_attributes).to include('pinned_message_id' => message.id,
                                                                   'starred_message_ids' => [message.id])
    end

    it 'unpins and unstars' do
      conversation.update!(additional_attributes: { 'pinned_message_id' => message.id, 'starred_message_ids' => [message.id] })

      post "#{base_url}/message_marks", params: { message_id: message.id, kind: 'pin', active: false },
                                        headers: agent.create_new_auth_token, as: :json
      post "#{base_url}/message_marks", params: { message_id: message.id, kind: 'star', active: false },
                                        headers: agent.create_new_auth_token, as: :json

      expect(conversation.reload.additional_attributes).to include('pinned_message_id' => nil, 'starred_message_ids' => [])
    end
  end

  describe 'ask the AI about a message' do
    let(:message) { create(:message, conversation: conversation, account: account, inbox: inbox, content: 'Qual o valor?') }

    it 'returns the copilot answer' do
      service = instance_double(Captain::AskAboutMessageService, perform: { message: 'O cliente quer saber o valor da fatura.' })
      allow(Captain::AskAboutMessageService).to receive(:new).and_return(service)

      post "#{base_url}/ask_ai", params: { message_id: message.id, question: 'O que ele quer?' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['message']).to eq('O cliente quer saber o valor da fatura.')
    end
  end

  describe 'message search' do
    it 'finds the customer and agent messages with the text, latest first' do
      older = create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :incoming,
                               content: 'Minha internet caiu', created_at: 2.hours.ago)
      newer = create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :outgoing,
                               content: 'Vou verificar sua INTERNET', created_at: 1.hour.ago)
      create(:message, conversation: conversation, account: account, inbox: inbox, message_type: :activity, content: 'internet')
      create(:message, account: account, inbox: inbox, message_type: :incoming, content: 'internet de outro atendimento')

      get "#{base_url}/message_search", params: { q: 'internet' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['payload'].pluck('id')).to eq([newer.id, older.id])
    end

    it 'asks for at least two characters' do
      get "#{base_url}/message_search", params: { q: 'a' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'customer recurrence' do
    let(:url) { "#{base_url}/recurrence" }

    it 'counts the other conversations of the same number, saved with or without the ninth digit' do
      contact.update!(phone_number: '+5575992511474')
      without_ninth = create(:contact, account: account, phone_number: '+557592511474')
      create(:conversation, account: account, inbox: other_inbox, contact: contact, created_at: 3.days.ago)
      create(:conversation, account: account, inbox: inbox, contact: without_ninth, created_at: 10.days.ago)
      create(:conversation, account: account, inbox: inbox, contact: contact, created_at: 40.days.ago)
      create(:conversation, account: account, inbox: inbox)

      get url, headers: agent.create_new_auth_token, as: :json

      expect(response.parsed_body['count']).to eq(2)
      expect(response.parsed_body['payload'].first['inbox_name']).to eq('Suporte')

      get url, params: { days: 8 }, headers: agent.create_new_auth_token

      expect(response.parsed_body['count']).to eq(1)
    end

    it 'counts the conversations of the other phones of the selected HubSoft customer' do
      contact.update!(phone_number: '+5575992511474')
      landline = create(:contact, account: account, phone_number: '+557532410000')
      other_mobile = create(:contact, account: account, phone_number: '+557591112222')
      create(:conversation, account: account, inbox: inbox, contact: landline, created_at: 2.days.ago)
      create(:conversation, account: account, inbox: inbox, contact: other_mobile, created_at: 2.days.ago)

      get url, params: { phones: ['(75) 3241-0000', '75 9111-2222'] }, headers: agent.create_new_auth_token

      expect(response.parsed_body['count']).to eq(2)
      expect(response.parsed_body['payload'].pluck('phone')).to contain_exactly('+557532410000', '+557591112222')

      get url, headers: agent.create_new_auth_token

      expect(response.parsed_body['count']).to eq(0)
    end

    it 'counts only the conversations about the chosen HubSoft service' do
      create(:conversation, account: account, inbox: inbox, contact: contact, created_at: 2.days.ago,
                            custom_attributes: { 'hubsoft_servico_id' => 11_000 })
      create(:conversation, account: account, inbox: inbox, contact: contact, created_at: 3.days.ago,
                            custom_attributes: { 'hubsoft_servico_id' => 12_000 })
      create(:conversation, account: account, inbox: inbox, contact: contact, created_at: 4.days.ago)

      get url, params: { service_id: 11_000 }, headers: agent.create_new_auth_token

      expect(response.parsed_body['count']).to eq(1)
      expect(response.parsed_body['payload'].first['service_id']).to eq(11_000)

      get url, headers: agent.create_new_auth_token

      expect(response.parsed_body['count']).to eq(3)
    end

    it 'accepts only the offered periods' do
      get url, params: { days: 7 }, headers: agent.create_new_auth_token

      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  describe 'hand to the bot' do
    let(:url) { "#{base_url}/toggle_status" }

    it 'lets agents hand the conversation to the bot by default' do
      post url, params: { status: 'pending' }, headers: agent.create_new_auth_token, as: :json

      expect(response).to have_http_status(:ok)
      expect(conversation.reload).to be_pending
    end

    it 'keeps it to administrators once the account turns it off for agents' do
      account.update!(agents_hand_to_bot: false)

      post url, params: { status: 'pending' }, headers: agent.create_new_auth_token, as: :json
      expect(response).to have_http_status(:forbidden)
      expect(conversation.reload).to be_open

      create(:inbox_member, user: admin, inbox: inbox)
      post url, params: { status: 'pending' }, headers: admin.create_new_auth_token, as: :json
      expect(conversation.reload).to be_pending
    end
  end
end
