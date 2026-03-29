RSpec.describe Approval, type: :model do
  describe "validations" do
    it { is_expected.to validate_presence_of(:previous_status) }
    it { is_expected.to validate_presence_of(:new_status) }
  end

  describe "associations" do
    it { is_expected.to belong_to(:time_off_request) }
    it { is_expected.to belong_to(:approver).class_name("User") }
  end

  describe "status_actually_changed" do
    it "is invalid when previous and new status are the same" do
      approval = build(:approval, previous_status: :pending, new_status: :pending)
      expect(approval).not_to be_valid
      expect(approval.errors[:new_status]).to include("must differ from previous status")
    end
  end

  describe "immutability" do
    it "raises on update" do
      approval = create(:approval)
      expect { approval.update!(comment: "changed") }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end

    it "raises on destroy" do
      approval = create(:approval)
      expect { approval.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
    end
  end
end
