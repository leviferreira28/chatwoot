FactoryBot.define do
  factory :appointment do
    account
    user
    contact { association :contact, account: account }
    due_at { 1.hour.from_now }
    description { 'Retornar com a data da instalação' }
  end
end
