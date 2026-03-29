require "rails_helper"

RSpec.describe Approvals::ProcessDecision do
  let(:department)    { create(:department) }
  let(:manager)       { create(:user, role: :manager, department: department) }
  let(:employee)      { create(:user, role: :employee, department: department, manager: manager) }
  let(:admin)         { create(:user, role: :admin, department: department) }
  let(:time_off_type) { create(:time_off_type) }

  let!(:pending_request) do
    create(:time_off_request,
      user: employee, time_off_type: time_off_type,
      start_date: Date.current + 5.days, end_date: Date.current + 7.days,
      status: :pending)
  end

  describe "#call" do
    context "manager approves a direct report's request" do
      subject do
        described_class.new(
          time_off_request: pending_request,
          approver: manager,
          decision: :approved,
          comment: "Enjoy!"
        ).call
      end

      it "returns a successful result" do
        result = subject
        expect(result.success?).to be true
      end

      it "transitions the request to approved" do
        subject
        expect(pending_request.reload).to be_approved
      end

      it "sets approved_by and approved_at" do
        subject
        pending_request.reload
        expect(pending_request.approved_by_id).to eq(manager.id)
        expect(pending_request.approved_at).to be_present
      end

      it "creates an audit record" do
        expect { subject }.to change(Approval, :count).by(1)

        audit = Approval.last
        expect(audit.previous_status).to eq("pending")
        expect(audit.new_status).to eq("approved")
        expect(audit.approver_id).to eq(manager.id)
        expect(audit.comment).to eq("Enjoy!")
      end

      it "enqueues a notification job" do
        expect { subject }.to have_enqueued_job(TimeOffNotificationJob)
          .with(pending_request.id, "approved")
      end
    end

    context "manager denies a direct report's request" do
      subject do
        described_class.new(
          time_off_request: pending_request,
          approver: manager,
          decision: :denied,
          comment: "Conflicts with deadline"
        ).call
      end

      it "transitions the request to denied" do
        subject
        expect(pending_request.reload).to be_denied
      end

      it "creates a denial audit record" do
        subject
        audit = Approval.last
        expect(audit.new_status).to eq("denied")
      end
    end

    context "admin approves any request" do
      it "succeeds regardless of reporting line" do
        result = described_class.new(
          time_off_request: pending_request,
          approver: admin,
          decision: :approved
        ).call

        expect(result.success?).to be true
        expect(pending_request.reload).to be_approved
      end
    end

    context "employee tries to approve" do
      let(:other_employee) { create(:user, role: :employee, department: department) }

      it "returns a failure with authorization error" do
        result = described_class.new(
          time_off_request: pending_request,
          approver: other_employee,
          decision: :approved
        ).call

        expect(result.success?).to be false
        expect(result.error).to include("Not authorized")
        expect(pending_request.reload).to be_pending
      end
    end

    context "request is not pending" do
      before { pending_request.update_columns(status: TimeOffRequest.statuses[:approved]) }

      it "returns a failure" do
        result = described_class.new(
          time_off_request: pending_request,
          approver: manager,
          decision: :denied
        ).call

        expect(result.success?).to be false
        expect(result.error).to include("not in pending status")
      end
    end

    context "invalid decision value" do
      it "returns a failure" do
        result = described_class.new(
          time_off_request: pending_request,
          approver: manager,
          decision: :cancelled
        ).call

        expect(result.success?).to be false
        expect(result.error).to include("Decision must be")
      end
    end
  end
end
