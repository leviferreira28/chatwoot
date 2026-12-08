FactoryBot.define do
  factory :agent_sip_credential do
    account
    user { association :user, account: account }
    sequence(:sip_username) { |n| "tenant_#{100 + n}_wss" }
    sip_password { 'secret' }
  end
end
