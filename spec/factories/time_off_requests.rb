FactoryBot.define do
  factory :time_off_request do
    user
    time_off_type
    start_date { Date.current + 1.day }
    end_date   { Date.current + 3.days }
    status     { :pending }
    reason     { "Need some rest" }
  end
end
