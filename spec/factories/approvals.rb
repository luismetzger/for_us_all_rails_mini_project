FactoryBot.define do
  factory :approval do
    time_off_request
    approver factory: :user
    previous_status { :pending }
    new_status { :approved }
    comment { "Looks good" }
  end
end
