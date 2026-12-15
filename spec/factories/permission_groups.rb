FactoryBot.define do
  factory :permission_group do
    account
    sequence(:name) { |n| "Grupo #{n}" }
    permissions { [] }
  end
end
