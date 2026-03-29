FactoryBot.define do
  factory :user do
    first_name { Faker::Name.first_name }
    last_name  { Faker::Name.last_name }
    email      { Faker::Internet.unique.email }
    password   { "password123" }
    role       { :employee }
    department

    trait(:manager) { role { :manager } }
    trait(:admin)   { role { :admin } }
  end
end
