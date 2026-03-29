require "rails_helper"

RSpec.describe "HTML TimeOffRequests", type: :request do
  let(:department) { create(:department) }
  let(:manager) { create(:user, role: :manager, department: department) }
  let(:employee) { create(:user, role: :employee, department: department, manager: manager) }
  let(:other_employee) { create(:user, role: :employee, department: department, manager: manager) }
  let(:time_off_type) { create(:time_off_type) }

  let!(:pending_request) do
    create(:time_off_request, user: employee, time_off_type: time_off_type,
      start_date: Date.current + 5.days, end_date: Date.current + 7.days, status: :pending)
  end

  # -- INDEX --

  describe "GET /time_off_requests" do
    context "as employee" do
      before { sign_in employee }

      it "lists own requests" do
        get time_off_requests_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(time_off_type.name)
      end

      it "does not show other employees' requests" do
        other_req = create(:time_off_request, user: other_employee, time_off_type: time_off_type,
          start_date: Date.current + 10.days, end_date: Date.current + 12.days)
        get time_off_requests_path
        expect(response.body).not_to include(other_employee.full_name)
      end

      it "filters by status" do
        create(:time_off_request, user: employee, time_off_type: time_off_type,
          start_date: Date.current + 20.days, end_date: Date.current + 22.days, status: :approved,
          approver: manager, approved_at: Time.current)
        get time_off_requests_path(status: "pending")
        expect(response.body).to include("Pending")
      end
    end

    context "as manager" do
      before { sign_in manager }

      it "shows own and direct reports' requests" do
        get time_off_requests_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(employee.full_name)
      end
    end
  end

  # -- NEW --

  describe "GET /time_off_requests/new" do
    before { sign_in employee }

    it "renders form" do
      get new_time_off_request_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("New Time-Off Request")
    end

    it "renders end_date with min set to today" do
      get new_time_off_request_path
      expect(response.body).to include("data-date-sync-target=\"end\"")
      expect(response.body).to include("min=\"#{Date.current}\"")
    end

    it "wires date-sync Stimulus controller" do
      get new_time_off_request_path
      expect(response.body).to include('data-controller="date-sync"')
      expect(response.body).to include('data-date-sync-target="start"')
      expect(response.body).to include("date-sync#syncMin")
    end
  end

  # -- CREATE --

  describe "POST /time_off_requests" do
    before { sign_in employee }

    let(:valid_params) do
      {
        time_off_request: {
          time_off_type_id: time_off_type.id,
          start_date: Date.current + 30.days,
          end_date: Date.current + 32.days,
          reason: "Vacation trip"
        }
      }
    end

    it "creates request and redirects with notice" do
      expect { post time_off_requests_path, params: valid_params }.to change(TimeOffRequest, :count).by(1)
      expect(response).to redirect_to(TimeOffRequest.last)
      follow_redirect!
      expect(response.body).to include("successfully created")
    end

    it "re-renders form with past start_date" do
      post time_off_requests_path, params: {
        time_off_request: valid_params[:time_off_request].merge(start_date: Date.yesterday)
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("cannot be in the past")
    end

    it "re-renders form when end_date before start_date" do
      post time_off_requests_path, params: {
        time_off_request: valid_params[:time_off_request].merge(
          start_date: Date.current + 30.days, end_date: Date.current + 28.days
        )
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("must be on or after start date")
    end

    it "re-renders form with overlapping dates" do
      post time_off_requests_path, params: {
        time_off_request: valid_params[:time_off_request].merge(
          start_date: pending_request.start_date, end_date: pending_request.end_date
        )
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("overlaps")
    end

    it "rejects reason longer than 1000 characters" do
      post time_off_requests_path, params: {
        time_off_request: valid_params[:time_off_request].merge(reason: "x" * 1001)
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end

  # -- SHOW --

  describe "GET /time_off_requests/:id" do
    context "as owner" do
      before { sign_in employee }

      it "shows request detail" do
        get time_off_request_path(pending_request)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(time_off_type.name)
      end
    end

    context "as another employee" do
      before { sign_in other_employee }

      it "is forbidden" do
        get time_off_request_path(pending_request)
        expect(response).to redirect_to(root_path)
      end
    end

    context "as the employee's manager" do
      before { sign_in manager }

      it "shows the request" do
        get time_off_request_path(pending_request)
        expect(response).to have_http_status(:ok)
      end
    end
  end

  # -- EDIT --

  describe "GET /time_off_requests/:id/edit" do
    before { sign_in employee }

    it "renders edit form for pending request owner" do
      get edit_time_off_request_path(pending_request)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Edit Time-Off Request")
    end

    it "sets end_date min to match the existing start_date" do
      get edit_time_off_request_path(pending_request)
      expect(response.body).to include("min=\"#{pending_request.start_date}\"")
    end

    it "is forbidden for approved request" do
      pending_request.update_columns(status: TimeOffRequest.statuses[:approved])
      get edit_time_off_request_path(pending_request)
      expect(response).to redirect_to(root_path)
    end
  end

  # -- UPDATE --

  describe "PATCH /time_off_requests/:id" do
    before { sign_in employee }

    it "updates pending request" do
      patch time_off_request_path(pending_request), params: {
        time_off_request: { reason: "Updated reason" }
      }
      expect(response).to redirect_to(pending_request)
      expect(pending_request.reload.reason).to eq("Updated reason")
    end

    it "is forbidden for non-pending request" do
      pending_request.update_columns(status: TimeOffRequest.statuses[:approved])
      patch time_off_request_path(pending_request), params: {
        time_off_request: { reason: "Nope" }
      }
      expect(response).to redirect_to(root_path)
    end
  end

  # -- DELETE --

  describe "DELETE /time_off_requests/:id" do
    before { sign_in employee }

    it "cancels pending request" do
      expect { delete time_off_request_path(pending_request) }.to change(TimeOffRequest, :count).by(-1)
      expect(response).to redirect_to(time_off_requests_path)
    end

    it "is forbidden for approved request" do
      pending_request.update_columns(status: TimeOffRequest.statuses[:approved])
      delete time_off_request_path(pending_request)
      expect(response).to redirect_to(root_path)
    end

    context "as non-owner" do
      before { sign_in other_employee }

      it "is forbidden" do
        delete time_off_request_path(pending_request)
        expect(response).to redirect_to(root_path)
      end
    end
  end
end
