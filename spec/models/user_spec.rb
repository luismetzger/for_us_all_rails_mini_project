RSpec.describe User, type: :model do
  describe "validations" do
    it { is_expected.to validate_presence_of(:first_name) }
    it { is_expected.to validate_presence_of(:last_name) }
    it { is_expected.to validate_presence_of(:role) }
  end

  describe "associations" do
    it { is_expected.to belong_to(:department) }
    it { is_expected.to belong_to(:manager).class_name("User").optional }
    it { is_expected.to have_many(:direct_reports).class_name("User").dependent(:nullify) }
    it { is_expected.to have_many(:time_off_requests).dependent(:destroy) }
  end

  describe "manager_cannot_be_self" do
    it "is invalid when manager_id equals id" do
      user = create(:user)
      user.manager_id = user.id
      expect(user).not_to be_valid
      expect(user.errors[:manager_id]).to include("cannot be yourself")
    end
  end

  describe "#full_name" do
    it "returns first and last name" do
      user = build(:user, first_name: "John", last_name: "Doe")
      expect(user.full_name).to eq("John Doe")
    end
  end

  describe "#manages?" do
    it "returns true for direct reports" do
      manager = create(:user, :manager)
      employee = create(:user, manager: manager)
      expect(manager.manages?(employee)).to be true
    end

    it "returns false for non-reports" do
      manager = create(:user, :manager)
      other = create(:user)
      expect(manager.manages?(other)).to be false
    end
  end
end
