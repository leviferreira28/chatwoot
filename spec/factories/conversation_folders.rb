FactoryBot.define do
  factory :conversation_folder do
    account
    user
    sequence(:name) { |n| "Pasta #{n}" }
    color { 'blue' }
  end
end
