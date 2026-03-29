RSpec.describe "Api::V1::TimeOffRequests", type: :request do
  let(:department) { create(:department) }
  let(:manager) { create(:user, :manager, department: department) }
  let(:employee) { create(:user, department: department, manager: manager) }
  let(:time_off_type) { create(:time_off_type) }

  describe "GET /api/v1/time_off_requests" do
    context "unauthenticated" do
      it "returns 401" do
        get "/api/v1/time_off_requests"
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "as employee" do
      before { sign_in employee }

      it "returns only own requests" do
        create(:time_off_request, user: employee, time_off_type: time_off_type)
        other = create(:user, department: department, manager: manager)
        create(:time_off_request, user: other, time_off_type: time_off_type)

        get "/api/v1/time_off_requests"
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body["data"].length).to eq(1)
      end
    end

    context "as manager" do
      before { sign_in manager }

      it "returns own and direct reports requests" do
        create(:time_off_request, user: employee, time_off_type: time_off_type)
        create(:time_off_request, user: manager, time_off_type: time_off_type)

        get "/api/v1/time_off_requests"
        body = JSON.parse(response.body)
        expect(body["data"].length).to eq(2)
      end
    end
  end

  describe "POST /api/v1/time_off_requests" do
    before { sign_in employee }

    it "creates a request" do
      post "/api/v1/time_off_requests", params: {
        time_off_request: {
          time_off_type_id: time_off_type.id,
          start_date: Date.current + 5.days,
          end_date: Date.current + 7.days,
          reason: "Vacation"
        }
      }
      expect(response).to have_http_status(:created)
      body = JSON.parse(response.body)
      expect(body.dig("data", "attributes", "status")).to eq("pending")
    end

    it "returns 422 for past start date" do
      post "/api/v1/time_off_requests", params: {
        time_off_request: {
          time_off_type_id: time_off_type.id,
          start_date: Date.yesterday,
          end_date: Date.today,
          reason: "Oops"
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it "returns 422 for overlapping dates" do
      create(:time_off_request, user: employee, time_off_type: time_off_type,
        start_date: Date.current + 5.days, end_date: Date.current + 10.days)

      post "/api/v1/time_off_requests", params: {
        time_off_request: {
          time_off_type_id: time_off_type.id,
          start_date: Date.current + 7.days,
          end_date: Date.current + 12.days,
          reason: "Overlap"
        }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
