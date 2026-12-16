FactoryBot.define do
  factory :credential do
    account { nil }
    sequence(:name) { |n| "Credencial #{n}" }
    provider { 'openai' }
    api_key { 'sk-test-1234567890' }
  end
end
