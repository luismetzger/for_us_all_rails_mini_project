RSpec.describe "Api::V1::Approvals", type: :request do
  let(:department) { create(:department) }
  let(:manager) { create(:user, :manager, department: department) }
  let(:employee) { create(:user, department: department, manager: manager) }
  let(:other_employee) { create(:user, department: department, manager: manager) }
  let(:time_off_type) { create(:time_off_type) }

  let!(:pending_request) do
    create(:time_off_request,
      user: employee, time_off_type: time_off_type,
      start_date: Date.current + 3.days, end_date: Date.current + 5.days,
      status: :pending)
  end

  describe "POST /api/v1/time_off_requests/:id/approve" do
    context "as the employee's manager" do
      before { sign_in manager }

      it "approves the request and creates an audit record" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve",
             params: { approval: { comment: "Enjoy your time off" } }

        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body.dig("data", "attributes", "status")).to eq("approved")

        pending_request.reload
        expect(pending_request).to be_approved
        expect(pending_request.approved_by_id).to eq(manager.id)
        expect(pending_request.approved_at).to be_present

        audit = pending_request.approvals.last
        expect(audit.previous_status).to eq("pending")
        expect(audit.new_status).to eq("approved")
        expect(audit.approver_id).to eq(manager.id)
      end
    end

    context "as a regular employee" do
      before { sign_in other_employee }

      it "returns forbidden" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve",
             params: { approval: { comment: "I approve myself" } }

        expect(response).to have_http_status(:forbidden)
        pending_request.reload
        expect(pending_request).to be_pending
      end
    end

    context "as an admin" do
      let(:admin) { create(:user, :admin, department: department) }
      before { sign_in admin }

      it "approves any request regardless of reporting line" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve",
             params: { approval: { comment: "Admin override" } }

        expect(response).to have_http_status(:ok)
        pending_request.reload
        expect(pending_request).to be_approved
        expect(pending_request.approved_by_id).to eq(admin.id)
      end
    end

    context "when the request is already approved" do
      before do
        pending_request.update_columns(
          status: TimeOffRequest.statuses[:approved],
          approved_by_id: manager.id, approved_at: Time.current)
        sign_in manager
      end

      it "returns unprocessable entity" do
        post "/api/v1/time_off_requests/#{pending_request.id}/approve"
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end
  end

  describe "POST /api/v1/time_off_requests/:id/deny" do
    before { sign_in manager }

    it "denies the request" do
      post "/api/v1/time_off_requests/#{pending_request.id}/deny",
           params: { approval: { comment: "Not this time" } }

      expect(response).to have_http_status(:ok)
      pending_request.reload
      expect(pending_request).to be_denied
    end
  end
end
