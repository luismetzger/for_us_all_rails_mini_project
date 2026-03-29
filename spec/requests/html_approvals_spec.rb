require "rails_helper"

RSpec.describe "HTML Approvals", type: :request do
  let(:department) { create(:department) }
  let(:manager) { create(:user, role: :manager, department: department) }
  let(:employee) { create(:user, role: :employee, department: department, manager: manager) }
  let(:admin) { create(:user, role: :admin, department: department) }
  let(:time_off_type) { create(:time_off_type) }

  let!(:pending_request) do
    create(:time_off_request, user: employee, time_off_type: time_off_type,
      start_date: Date.current + 5.days, end_date: Date.current + 7.days, status: :pending)
  end

  # -- INDEX --

  describe "GET /approvals" do
    context "as manager" do
      before { sign_in manager }

      it "shows pending requests for direct reports" do
        get approvals_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(employee.full_name)
      end

      it "shows empty state when no pending requests" do
        pending_request.destroy
        get approvals_path
        expect(response.body).to include("All caught up")
      end
    end

    context "as admin" do
      let(:other_dept) { create(:department) }
      let(:other_mgr) { create(:user, role: :manager, department: other_dept) }
      let(:other_emp) { create(:user, role: :employee, department: other_dept, manager: other_mgr) }
      let!(:other_request) do
        create(:time_off_request, user: other_emp, time_off_type: time_off_type,
          start_date: Date.current + 10.days, end_date: Date.current + 12.days, status: :pending)
      end

      before { sign_in admin }

      it "shows all pending requests across the org" do
        get approvals_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(employee.full_name)
        expect(response.body).to include(other_emp.full_name)
      end
    end

    context "as employee" do
      before { sign_in employee }

      it "redirects with not authorized alert" do
        get approvals_path
        expect(response).to redirect_to(root_path)
        follow_redirect!
        expect(response.body).to include("not authorized")
      end
    end
  end

  # -- APPROVE --

  describe "POST /approvals/:id/approve" do
    context "as manager of the employee" do
      before { sign_in manager }

      it "approves and redirects with notice" do
        post approve_approval_path(pending_request)
        expect(response).to redirect_to(approvals_path)
        follow_redirect!
        expect(response.body).to include("approved")
        expect(pending_request.reload).to be_approved
      end

      it "returns error flash for already-approved request" do
        pending_request.update_columns(
          status: TimeOffRequest.statuses[:approved],
          approved_by_id: manager.id, approved_at: Time.current
        )
        post approve_approval_path(pending_request)
        expect(response).to redirect_to(approvals_path)
        follow_redirect!
        expect(response.body).to include("not in pending status")
      end
    end

    context "as admin" do
      before { sign_in admin }

      it "approves any request regardless of reporting line" do
        post approve_approval_path(pending_request)
        expect(response).to redirect_to(approvals_path)
        expect(pending_request.reload).to be_approved
        expect(pending_request.approved_by_id).to eq(admin.id)
      end
    end

    context "as manager of a non-report" do
      let(:other_dept) { create(:department) }
      let(:other_manager) { create(:user, role: :manager, department: other_dept) }

      before { sign_in other_manager }

      it "returns error flash for unauthorized approval" do
        post approve_approval_path(pending_request)
        expect(response).to redirect_to(approvals_path)
        follow_redirect!
        expect(response.body).to include("Not authorized")
      end
    end
  end

  # -- DENY --

  describe "POST /approvals/:id/deny" do
    context "as manager" do
      before { sign_in manager }

      it "denies and redirects with notice" do
        post deny_approval_path(pending_request)
        expect(response).to redirect_to(approvals_path)
        follow_redirect!
        expect(response.body).to include("denied")
        expect(pending_request.reload).to be_denied
      end
    end

    context "as employee" do
      let(:other_emp) { create(:user, role: :employee, department: department) }

      before { sign_in other_emp }

      it "returns error for unauthorized denial" do
        post deny_approval_path(pending_request)
        expect(response).to redirect_to(approvals_path)
        expect(flash[:alert]).to include("Not authorized")
      end
    end
  end
end
