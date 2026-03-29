RSpec.describe Department, type: :model do
  describe "validations" do
    subject { build(:department) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name) }
  end

  describe "associations" do
    it { is_expected.to have_many(:users).dependent(:restrict_with_error) }
  end
end
