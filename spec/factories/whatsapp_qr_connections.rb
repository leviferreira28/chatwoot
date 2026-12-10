FactoryBot.define do
  factory :whatsapp_qr_connection do
    inbox { create(:channel_api, webhook_url: nil).inbox }
    account { inbox.account }
    provider { 'evolution_go' }
    instance_id { SecureRandom.uuid }
    status { 'connected' }
  end
end
