FactoryBot.define do
  factory :evolution_go_connection do
    inbox { create(:channel_api, webhook_url: nil).inbox }
    account { inbox.account }
    instance_id { SecureRandom.uuid }
    status { 'connected' }
  end
end
