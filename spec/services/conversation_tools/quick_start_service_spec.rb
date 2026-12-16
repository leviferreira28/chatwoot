require 'rails_helper'

describe ConversationTools::QuickStartService do
  include_context 'with WhatsApp QR encryption'

  let(:transport) { create(:whatsapp_qr_connection) }
  let(:account) { transport.account }
  let(:official) do
    create(:channel_whatsapp, provider: 'whatsapp_cloud', sync_templates: false, validate_provider_config: false, account: account)
  end
  let(:user) { create(:user, account: account, role: :administrator) }
  let(:client) { instance_double(WhatsappQr::Client) }

  before { allow(WhatsappQr::Client).to receive(:for).and_return(client) }

  def start(inbox)
    described_class.new(account: account, inbox: inbox, user: user, phone: '+5575999990000', keep_number: true).perform
  end

  context 'with an official inbox in hybrid mode' do
    before { official.assign_hybrid_transport!(transport.inbox) }

    it 'asks the linked unofficial session and stops a number with no WhatsApp' do
      allow(client).to receive(:on_whatsapp?).with(number: '5575999990000').and_return(false)

      expect { start(official.inbox) }.to raise_error(ConversationTools::Error, I18n.t('errors.conversation_tools.not_on_whatsapp'))
      expect(WhatsappQr::Client).to have_received(:for).with(transport)
    end

    it 'starts the conversation when the session says the number has WhatsApp' do
      allow(client).to receive(:on_whatsapp?).and_return(true)

      expect(start(official.inbox).inbox).to eq(official.inbox)
    end
  end

  it "doesn't ask anyone for an official inbox without hybrid mode" do
    expect(start(official.inbox).inbox).to eq(official.inbox)
    expect(WhatsappQr::Client).not_to have_received(:for)
  end
end
