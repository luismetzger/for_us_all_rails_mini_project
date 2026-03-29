RSpec.describe TimeOffRequestMailer, type: :mailer do
  let(:department) { create(:department) }
  let(:manager) { create(:user, :manager, department: department) }
  let(:employee) { create(:user, department: department, manager: manager) }
  let(:time_off_type) { create(:time_off_type, name: "Vacation") }
  let(:request_record) do
    create(:time_off_request, user: employee, time_off_type: time_off_type)
  end

  describe "#request_created" do
    let(:mail) { described_class.request_created(request_record) }

    it "sends to the employee's manager" do
      expect(mail.to).to eq([ manager.email ])
    end

    it "includes the employee's name in the subject" do
      expect(mail.subject).to include(employee.full_name)
    end

    it "renders the employee's name in the body" do
      expect(mail.body.encoded).to include(employee.full_name)
    end

    it "renders the time-off type" do
      expect(mail.body.encoded).to include("Vacation")
    end

    it "renders the date range" do
      expect(mail.body.encoded).to include(request_record.start_date.to_s)
      expect(mail.body.encoded).to include(request_record.end_date.to_s)
    end

    it "renders the duration in days" do
      expect(mail.body.encoded).to include("#{request_record.duration_days} days")
    end
  end

  describe "#request_status_changed" do
    before do
      request_record.update_columns(
        status: TimeOffRequest.statuses[:approved],
        approved_by_id: manager.id,
        approved_at: Time.current
      )
      request_record.reload
    end

    let(:mail) { described_class.request_status_changed(request_record, "approved") }

    it "sends to the requesting employee" do
      expect(mail.to).to eq([ employee.email ])
    end

    it "includes the event in the subject" do
      expect(mail.subject).to include("approved")
    end

    it "renders the event in the body" do
      expect(mail.body.encoded).to include("approved")
    end

    it "renders the approver's name" do
      expect(mail.body.encoded).to include(manager.full_name)
    end

    context "when denied" do
      let(:mail) { described_class.request_status_changed(request_record, "denied") }

      before do
        request_record.update_columns(status: TimeOffRequest.statuses[:denied])
        request_record.reload
      end

      it "includes denied in the subject" do
        expect(mail.subject).to include("denied")
      end

      it "renders denied in the body" do
        expect(mail.body.encoded).to include("denied")
      end
    end
  end
end
