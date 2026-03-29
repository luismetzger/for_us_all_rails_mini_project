RSpec.describe ApprovalPolicy do
  let(:department) { create(:department) }
  let(:employee) { create(:user, department: department) }
  let(:manager) { create(:user, :manager, department: department) }
  let(:admin) { create(:user, :admin, department: department) }

  subject { described_class.new(user, :approval) }

  describe "#index?" do
    context "as employee" do
      let(:user) { employee }
      it { expect(subject.index?).to be true }
    end

    context "as manager" do
      let(:user) { manager }
      it { expect(subject.index?).to be true }
    end

    context "as admin" do
      let(:user) { admin }
      it { expect(subject.index?).to be true }
    end
  end
end
