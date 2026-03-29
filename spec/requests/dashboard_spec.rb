require "rails_helper"

RSpec.describe "Dashboard", type: :request do
  let(:department) { create(:department) }
  let(:time_off_type) { create(:time_off_type) }

  describe "GET / (root)" do
    context "unauthenticated" do
      it "redirects to login" do
        get root_path
        expect(response).to redirect_to(new_user_session_path)
      end
    end

    context "as employee" do
      let(:employee) { create(:user, role: :employee, department: department) }

      before { sign_in employee }

      it "renders dashboard with quick info" do
        get root_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Dashboard")
        expect(response.body).to include(employee.first_name)
        expect(response.body).to include(department.name)
      end

      it "shows 'No requests yet' when employee has none" do
        get root_path
        expect(response.body).to include("No requests yet")
      end

      it "lists recent requests when they exist" do
        create(:time_off_request, user: employee, time_off_type: time_off_type,
          start_date: Date.current + 5.days, end_date: Date.current + 7.days)
        get root_path
        expect(response.body).to include(time_off_type.name)
      end

      it "does not show pending approvals section" do
        get root_path
        expect(response.body).not_to include("Pending Approvals")
      end
    end

    context "as manager" do
      let(:manager) { create(:user, role: :manager, department: department) }
      let(:employee) { create(:user, role: :employee, department: department, manager: manager) }

      before { sign_in manager }

      it "shows pending approvals for direct reports" do
        create(:time_off_request, user: employee, time_off_type: time_off_type,
          start_date: Date.current + 3.days, end_date: Date.current + 5.days, status: :pending)
        get root_path
        expect(response.body).to include("Pending Approvals")
        expect(response.body).to include(employee.full_name)
      end

      it "does not show pending approvals when no direct reports have requests" do
        get root_path
        expect(response.body).not_to include("Pending Approvals")
      end
    end

    context "as admin" do
      let(:admin) { create(:user, role: :admin, department: department) }
      let(:other_dept) { create(:department) }
      let(:other_manager) { create(:user, role: :manager, department: other_dept) }
      let(:other_employee) { create(:user, role: :employee, department: other_dept, manager: other_manager) }

      before { sign_in admin }

      it "shows all pending approvals across the organization" do
        create(:time_off_request, user: other_employee, time_off_type: time_off_type,
          start_date: Date.current + 3.days, end_date: Date.current + 5.days, status: :pending)
        get root_path
        expect(response.body).to include("Pending Approvals")
        expect(response.body).to include(other_employee.full_name)
      end
    end
  end
end
