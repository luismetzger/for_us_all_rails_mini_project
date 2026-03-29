RSpec.describe TimeOffType, type: :model do
  describe "validations" do
    subject { build(:time_off_type) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name) }
    it { is_expected.to validate_numericality_of(:default_allowance).is_greater_than_or_equal_to(0) }
  end

  describe "associations" do
    it { is_expected.to have_many(:time_off_requests).dependent(:restrict_with_error) }
  end
end
