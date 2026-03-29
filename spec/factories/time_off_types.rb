FactoryBot.define do
  factory :time_off_type do
    sequence(:name) { |n| "TimeOffType#{n}" }
    default_allowance { 15 }
    active { true }
  end
end
