require 'rails_helper'

RSpec.describe 'Appointments API', type: :request do
  let(:account) { create(:account) }
  let(:inbox) { create(:inbox, account: account) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:colleague) { create(:user, account: account, role: :agent) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:contact) { create(:contact, account: account) }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact, assignee: agent, status: :open) }
  let(:url) { "/api/v1/accounts/#{account.id}/appointments" }
  let(:due_at) { 2.hours.from_now.change(sec: 0) }

  before { create(:inbox_member, user: agent, inbox: inbox) }

  it 'schedules a return from the conversation, flags it and takes it out of the list until then' do
    post url, params: { conversation_id: conversation.display_id, due_at: due_at.to_i, description: 'Enviar orçamento',
                        hide_until_due: true }, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:success)
    appointment = Appointment.last
    expect(appointment).to have_attributes(user: agent, contact: contact, conversation: conversation, due_at: due_at)
    expect(conversation.reload).to be_snoozed
    expect(conversation.snoozed_until).to eq(due_at)
    expect(conversation.additional_attributes['callback']).to include('appointment_id' => appointment.id, 'due_at' => due_at.to_i)
    expect(conversation.messages.activity.last.content).to include('Enviar orçamento')
  end

  it 'schedules a future service from a contact alone' do
    post url, params: { contact_id: contact.id, due_at: due_at.to_i, description: 'Ligar para agendar a visita' },
              headers: agent.create_new_auth_token, as: :json

    expect(response.parsed_body).to include('conversation_id' => nil, 'description' => 'Ligar para agendar a visita')
  end

  it 'shows each agent only their own appointments and administrators all of them' do
    own = create(:appointment, account: account, user: agent)
    create(:appointment, account: account, user: colleague)

    get url, headers: agent.create_new_auth_token, as: :json
    expect(response.parsed_body.pluck('id')).to eq([own.id])

    get url, headers: admin.create_new_auth_token, as: :json
    expect(response.parsed_body.size).to eq(2)
  end

  it 'finishes the appointment and clears the pending return' do
    appointment = create(:appointment, account: account, user: agent, contact: contact, conversation: conversation)

    post "#{url}/#{appointment.id}/done", headers: agent.create_new_auth_token, as: :json

    expect(appointment.reload).to be_done
    expect(conversation.reload).not_to be_callback_pending
  end

  it 'brings back the conversation taken out of the list when the return is done before its time' do
    post url, params: { conversation_id: conversation.display_id, due_at: due_at.to_i, description: 'Enviar orçamento',
                        hide_until_due: true }, headers: agent.create_new_auth_token, as: :json
    expect(conversation.reload).to be_snoozed

    post "#{url}/#{Appointment.last.id}/done", headers: agent.create_new_auth_token, as: :json

    expect(conversation.reload).to be_open
    expect(conversation).not_to be_callback_pending
  end

  it 'does not let an agent finish a colleague appointment' do
    appointment = create(:appointment, account: account, user: colleague)

    post "#{url}/#{appointment.id}/done", headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:not_found)
    expect(appointment.reload).to be_pending
  end
end
