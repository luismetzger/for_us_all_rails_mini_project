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

  describe "GET /api/v1/time_off_requests/:id" do
    let!(:request_record) { create(:time_off_request, user: employee, time_off_type: time_off_type) }

    context "as the owner" do
      before { sign_in employee }

      it "returns the request with JSON:API structure" do
        get "/api/v1/time_off_requests/#{request_record.id}"
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body.dig("data", "id")).to eq(request_record.id)
        expect(body.dig("data", "type")).to eq("time_off_request")
        expect(body.dig("data", "attributes", "status")).to eq("pending")
      end
    end

    context "as another employee" do
      let(:other) { create(:user, department: department, manager: manager) }
      before { sign_in other }

      it "denies access" do
        get "/api/v1/time_off_requests/#{request_record.id}"
        expect(response).to have_http_status(:redirect)
      end
    end

    context "as the employee's manager" do
      before { sign_in manager }

      it "returns the request" do
        get "/api/v1/time_off_requests/#{request_record.id}"
        expect(response).to have_http_status(:ok)
      end
    end

    context "when record does not exist" do
      before { sign_in employee }

      it "returns 404" do
        get "/api/v1/time_off_requests/0"
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "PUT /api/v1/time_off_requests/:id" do
    let!(:request_record) { create(:time_off_request, user: employee, time_off_type: time_off_type) }

    context "as the owner with a pending request" do
      before { sign_in employee }

      it "updates the request" do
        put "/api/v1/time_off_requests/#{request_record.id}", params: {
          time_off_request: { reason: "Updated reason" }
        }
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body.dig("data", "attributes", "reason")).to eq("Updated reason")
      end

      it "returns 422 for invalid data" do
        put "/api/v1/time_off_requests/#{request_record.id}", params: {
          time_off_request: { end_date: request_record.start_date - 1.day }
        }
        expect(response).to have_http_status(:unprocessable_entity)
      end
    end

    context "as another employee" do
      let(:other) { create(:user, department: department, manager: manager) }
      before { sign_in other }

      it "denies access" do
        put "/api/v1/time_off_requests/#{request_record.id}", params: {
          time_off_request: { reason: "Hacking" }
        }
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when request is already approved" do
      before do
        request_record.update_columns(status: TimeOffRequest.statuses[:approved])
        sign_in employee
      end

      it "denies access to non-pending request" do
        put "/api/v1/time_off_requests/#{request_record.id}", params: {
          time_off_request: { reason: "Too late" }
        }
        expect(response).to have_http_status(:redirect)
      end
    end
  end

  describe "DELETE /api/v1/time_off_requests/:id" do
    let!(:request_record) { create(:time_off_request, user: employee, time_off_type: time_off_type) }

    context "as the owner with a pending request" do
      before { sign_in employee }

      it "deletes the request" do
        expect {
          delete "/api/v1/time_off_requests/#{request_record.id}"
        }.to change(TimeOffRequest, :count).by(-1)
        expect(response).to have_http_status(:no_content)
      end
    end

    context "as another employee" do
      let(:other) { create(:user, department: department, manager: manager) }
      before { sign_in other }

      it "denies access" do
        delete "/api/v1/time_off_requests/#{request_record.id}"
        expect(response).to have_http_status(:redirect)
      end
    end

    context "when request is approved" do
      before do
        request_record.update_columns(status: TimeOffRequest.statuses[:approved])
        sign_in employee
      end

      it "denies access to non-pending request" do
        delete "/api/v1/time_off_requests/#{request_record.id}"
        expect(response).to have_http_status(:redirect)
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
