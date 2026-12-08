FactoryBot.define do
  factory :pause_reason do
    account
    sequence(:name) { |n| "Pause reason #{n}" }
    max_duration_minutes { nil }
    active { true }
  end
end
