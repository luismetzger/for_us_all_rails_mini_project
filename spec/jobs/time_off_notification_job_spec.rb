RSpec.describe TimeOffNotificationJob, type: :job do
  let(:department) { create(:department) }
  let(:manager) { create(:user, :manager, department: department) }
  let(:employee) { create(:user, department: department, manager: manager) }
  let(:time_off_type) { create(:time_off_type) }
  let(:request_record) do
    create(:time_off_request, user: employee, time_off_type: time_off_type)
  end

  describe "#perform" do
    context "when event is 'created'" do
      it "sends request_created email to the manager" do
        expect {
          described_class.perform_now(request_record.id, "created")
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        mail = ActionMailer::Base.deliveries.last
        expect(mail.to).to eq([ manager.email ])
        expect(mail.subject).to include(employee.full_name)
      end

      context "when employee has no manager" do
        let(:employee_no_mgr) { create(:user, department: department, manager: nil) }
        let(:request_no_mgr) do
          create(:time_off_request, user: employee_no_mgr, time_off_type: time_off_type)
        end

        it "does not send an email" do
          expect {
            described_class.perform_now(request_no_mgr.id, "created")
          }.not_to change { ActionMailer::Base.deliveries.count }
        end
      end
    end

    context "when event is 'approved'" do
      before do
        request_record.update_columns(
          status: TimeOffRequest.statuses[:approved],
          approved_by_id: manager.id,
          approved_at: Time.current
        )
      end

      it "sends status_changed email to the employee" do
        expect {
          described_class.perform_now(request_record.id, "approved")
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        mail = ActionMailer::Base.deliveries.last
        expect(mail.to).to eq([ employee.email ])
        expect(mail.subject).to include("approved")
      end
    end

    context "when event is 'denied'" do
      before do
        request_record.update_columns(
          status: TimeOffRequest.statuses[:denied],
          approved_by_id: manager.id,
          approved_at: Time.current
        )
      end

      it "sends status_changed email to the employee" do
        expect {
          described_class.perform_now(request_record.id, "denied")
        }.to change { ActionMailer::Base.deliveries.count }.by(1)

        mail = ActionMailer::Base.deliveries.last
        expect(mail.to).to eq([ employee.email ])
        expect(mail.subject).to include("denied")
      end
    end

    context "when request does not exist" do
      it "raises ActiveRecord::RecordNotFound" do
        expect {
          described_class.perform_now(-1, "created")
        }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end

  describe "queue" do
    it "is queued on the notifications queue" do
      expect(described_class.new.queue_name).to eq("notifications")
    end
  end
end
