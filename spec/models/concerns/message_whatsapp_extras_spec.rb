require 'rails_helper'

RSpec.describe MessageWhatsappExtras do
  let(:account) { create(:account) }
  let(:inbox) { create(:channel_whatsapp, account: account, sync_templates: false, validate_provider_config: false).inbox }
  let(:contact) { create(:contact, account: account, phone_number: '+5575999990000') }
  let(:conversation) { create(:conversation, account: account, inbox: inbox, contact: contact) }

  def customer_message(attributes = {})
    create(:message, { conversation: conversation, account: account, inbox: inbox, message_type: :incoming, sender: contact }.merge(attributes))
  end

  it 'marks a conversation started from an ad' do
    customer_message(content_attributes: { referral: { 'headline' => 'Plano 600 mega', 'source_type' => 'ad', 'ctwa_clid' => 'x' } })

    ad = conversation.reload.additional_attributes['ad_referral']
    expect(ad).to include('headline' => 'Plano 600 mega', 'source_type' => 'ad')
    expect(ad['at']).to be_present
  end

  it 'leaves other conversations alone' do
    customer_message

    expect(conversation.reload.additional_attributes).not_to have_key('ad_referral')
  end

  it 'looks for the WhatsApp picture of a contact without one' do
    expect { customer_message }.to have_enqueued_job(WhatsappQr::ContactAvatarJob).with(contact.id, inbox.id)
  end
end
