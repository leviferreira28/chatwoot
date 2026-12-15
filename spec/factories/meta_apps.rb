FactoryBot.define do
  factory :meta_app do
    sequence(:name) { |n| "App Meta #{n}" }
    sequence(:app_id) { |n| "90000000#{n}" }
    app_secret { 'meta-app-secret' }
    configuration_id { 'config-1' }
  end
end
