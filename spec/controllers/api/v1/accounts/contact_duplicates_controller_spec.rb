require 'rails_helper'

RSpec.describe 'Contact duplicates API', type: :request do
  let(:account) { create(:account) }
  let(:admin) { create(:user, account: account, role: :administrator) }
  let(:agent) { create(:user, account: account, role: :agent) }
  let(:url) { "/api/v1/accounts/#{account.id}/contact_duplicates" }
  let!(:with_nine) { create(:contact, account: account, name: 'Maria (9)', phone_number: '+5575999990000') }
  let!(:without_nine) { create(:contact, account: account, name: 'Maria', phone_number: '+557599990000') }

  it 'lists the pairs for administrators' do
    get url, headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body.first['reason']).to eq('ninth_digit')
    expect(response.parsed_body.first['contacts'].pluck('id')).to contain_exactly(with_nine.id, without_nine.id)
  end

  it 'is not available to agents' do
    get url, headers: agent.create_new_auth_token, as: :json

    expect(response).to have_http_status(:unauthorized)
  end

  it 'merges each pair into the number in the form WhatsApp uses' do
    conversation = create(:conversation, account: account, contact: with_nine)
    appointment = create(:appointment, account: account, user: admin, contact: with_nine)

    post "#{url}/merge_ninth_digit", headers: admin.create_new_auth_token, as: :json

    expect(response.parsed_body).to eq('merged' => 1)
    expect(Contact.exists?(with_nine.id)).to be(false)
    expect(conversation.reload.contact_id).to eq(without_nine.id)
    expect(appointment.reload.contact_id).to eq(without_nine.id)
    expect(AuditEntry.where(account: account, action: 'merge').count).to eq(1)
  end
end
