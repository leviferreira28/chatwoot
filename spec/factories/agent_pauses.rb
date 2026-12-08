FactoryBot.define do
  factory :agent_pause do
    account
    user { association :user, account: account }
    pause_reason { association :pause_reason, account: account }
    reason_name { pause_reason.name }
    max_duration_minutes { pause_reason.max_duration_minutes }
    started_at { 5.minutes.ago }
  end
end
