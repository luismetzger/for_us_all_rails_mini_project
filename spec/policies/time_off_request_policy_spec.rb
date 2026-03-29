require "rails_helper"

RSpec.describe TimeOffRequestPolicy do
  let(:department)    { create(:department) }
  let(:manager)       { create(:user, role: :manager, department: department) }
  let(:employee)      { create(:user, role: :employee, department: department, manager: manager) }
  let(:other_employee) { create(:user, role: :employee, department: department, manager: manager) }
  let(:admin)         { create(:user, role: :admin, department: department) }
  let(:time_off_type) { create(:time_off_type) }

  let(:pending_request) do
    create(:time_off_request,
      user: employee, time_off_type: time_off_type,
      start_date: Date.current + 3.days, end_date: Date.current + 5.days,
      status: :pending)
  end

  let(:approved_request) do
    create(:time_off_request,
      user: employee, time_off_type: time_off_type,
      start_date: Date.current + 10.days, end_date: Date.current + 12.days,
      status: :approved)
  end

  subject { described_class.new(user, record) }

  describe "#index?" do
    let(:record) { pending_request }

    %i[employee manager admin].each do |role|
      context "as #{role}" do
        let(:user) { send(role == :employee ? :employee : role) }
        it { expect(subject.index?).to be true }
      end
    end
  end

  describe "#show?" do
    let(:record) { pending_request }

    context "as the request owner" do
      let(:user) { employee }
      it { expect(subject.show?).to be true }
    end

    context "as the owner's manager" do
      let(:user) { manager }
      it { expect(subject.show?).to be true }
    end

    context "as admin" do
      let(:user) { admin }
      it { expect(subject.show?).to be true }
    end

    context "as another employee" do
      let(:user) { other_employee }
      it { expect(subject.show?).to be false }
    end
  end

  describe "#create?" do
    let(:record) { pending_request }

    context "as any authenticated user" do
      let(:user) { employee }
      it { expect(subject.create?).to be true }
    end
  end

  describe "#update?" do
    context "owner with pending request" do
      let(:user) { employee }
      let(:record) { pending_request }
      it { expect(subject.update?).to be true }
    end

    context "owner with approved request" do
      let(:user) { employee }
      let(:record) { approved_request }
      it { expect(subject.update?).to be false }
    end

    context "non-owner" do
      let(:user) { other_employee }
      let(:record) { pending_request }
      it { expect(subject.update?).to be false }
    end
  end

  describe "#destroy?" do
    context "owner with pending request" do
      let(:user) { employee }
      let(:record) { pending_request }
      it { expect(subject.destroy?).to be true }
    end

    context "owner with approved request" do
      let(:user) { employee }
      let(:record) { approved_request }
      it { expect(subject.destroy?).to be false }
    end
  end

  describe "#approve?" do
    let(:record) { pending_request }

    context "as the employee's manager" do
      let(:user) { manager }
      it { expect(subject.approve?).to be true }
    end

    context "as admin" do
      let(:user) { admin }
      it { expect(subject.approve?).to be true }
    end

    context "as a regular employee" do
      let(:user) { other_employee }
      it { expect(subject.approve?).to be false }
    end
  end

  describe "#deny?" do
    let(:record) { pending_request }

    context "as manager" do
      let(:user) { manager }
      it { expect(subject.deny?).to be true }
    end

    context "as employee" do
      let(:user) { other_employee }
      it { expect(subject.deny?).to be false }
    end
  end

  describe "Scope" do
    let!(:employee_request) { pending_request }
    let!(:other_request) do
      create(:time_off_request,
        user: other_employee, time_off_type: time_off_type,
        start_date: Date.current + 20.days, end_date: Date.current + 22.days)
    end

    context "as employee" do
      it "returns only own requests" do
        scope = described_class::Scope.new(employee, TimeOffRequest).resolve
        expect(scope).to contain_exactly(employee_request)
      end
    end

    context "as manager" do
      it "returns own and direct reports' requests" do
        scope = described_class::Scope.new(manager, TimeOffRequest).resolve
        expect(scope).to contain_exactly(employee_request, other_request)
      end
    end

    context "as admin" do
      it "returns all requests" do
        scope = described_class::Scope.new(admin, TimeOffRequest).resolve
        expect(scope).to contain_exactly(employee_request, other_request)
      end
    end
  end
end
