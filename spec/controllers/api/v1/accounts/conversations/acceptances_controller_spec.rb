require 'rails_helper'

RSpec.describe 'Conversation acceptance', type: :request do
  let(:account) { create(:account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:other_agent) { create(:user, account: account, role: :agent) }
  let(:inbox) { create(:inbox, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, status: :open) }

  before do
    create(:inbox_member, user: agent, inbox: inbox)
    create(:inbox_member, user: other_agent, inbox: inbox)
    conversation.update!(assignee: agent)
  end

  it 'lets the agent the conversation reached start it' do
    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/acceptance",
         headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:ok)
    expect(conversation.reload).not_to be_awaiting_accept
    expect(response.parsed_body['additional_attributes']).not_to have_key('awaiting_accept')
  end

  it 'sends the standard greeting as the agent, signed with their name' do
    account.update!(greeting_message: '{saudacao}, {nome_cliente}! Aqui é {nome_atendente}.')
    conversation.contact.update!(name: 'Maria Souza')
    agent.update!(name: 'Levi Ferreira', display_name: '')

    travel_to(Time.zone.parse('2026-12-22 14:00 UTC')) do
      post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/acceptance",
           headers: agent.create_new_auth_token, as: :json
    end

    greeting = I18n.t('conversations.standard_messages.greetings.morning')
    expect(response.parsed_body['greeting']).to eq('sent')
    expect(conversation.messages.outgoing.last).to have_attributes(sender: agent, private: false,
                                                                   content: "**Levi Ferreira:**\n#{greeting}, Maria! Aqui é Levi.")
  end

  it 'leaves the greeting out when the agent turned the signature off, and sends nothing without a greeting' do
    account.update!(greeting_message: 'Olá!')
    agent.update!(ui_settings: { "#{inbox.channel_type.downcase.sub('::', '_')}_signature_enabled" => false })

    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/acceptance",
         headers: agent.create_new_auth_token, as: :json
    expect(conversation.messages.outgoing.last.content).to eq('Olá!')

    other = create(:conversation, account: account, inbox: inbox, status: :open)
    other.update!(assignee: agent)
    account.update!(greeting_message: '')
    expect do
      post "/api/v1/accounts/#{account.id}/conversations/#{other.display_id}/acceptance", headers: agent.create_new_auth_token, as: :json
    end.not_to change(other.messages.outgoing, :count)
  end

  it 'refuses another agent' do
    post "/api/v1/accounts/#{account.id}/conversations/#{conversation.display_id}/acceptance",
         headers: other_agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unprocessable_entity)
    expect(conversation.reload).to be_awaiting_accept
  end
end
