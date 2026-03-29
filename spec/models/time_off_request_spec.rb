RSpec.describe TimeOffRequest, type: :model do
  describe "validations" do
    it { is_expected.to validate_presence_of(:start_date) }
    it { is_expected.to validate_presence_of(:end_date) }
    it { is_expected.to validate_length_of(:reason).is_at_most(1000) }
  end

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:time_off_type) }
    it { is_expected.to belong_to(:approver).class_name("User").optional }
    it { is_expected.to have_many(:approvals).dependent(:destroy) }
  end

  describe "no past start date" do
    let(:user) { create(:user) }
    let(:time_off_type) { create(:time_off_type) }

    it "is invalid when start_date is in the past" do
      request = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.yesterday, end_date: Date.today)
      expect(request).not_to be_valid
      expect(request.errors[:start_date]).to include("cannot be in the past")
    end

    it "is valid when start_date is today" do
      request = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current, end_date: Date.current + 2.days)
      expect(request).to be_valid
    end
  end

  describe "end_date_after_start_date" do
    it "is invalid when end_date is before start_date" do
      request = build(:time_off_request,
        start_date: Date.current + 5.days,
        end_date: Date.current + 3.days)
      expect(request).not_to be_valid
      expect(request.errors[:end_date]).to include("must be on or after start date")
    end
  end

  describe "overlapping requests" do
    let(:user) { create(:user) }
    let(:time_off_type) { create(:time_off_type) }

    before do
      create(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 5.days, end_date: Date.current + 10.days,
        status: :pending)
    end

    it "is invalid when dates fully overlap an existing non-denied request" do
      overlapping = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 6.days, end_date: Date.current + 8.days)
      expect(overlapping).not_to be_valid
      expect(overlapping.errors[:base]).to include("overlaps with an existing request")
    end

    it "is invalid when dates partially overlap" do
      overlapping = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 9.days, end_date: Date.current + 14.days)
      expect(overlapping).not_to be_valid
      expect(overlapping.errors[:base]).to include("overlaps with an existing request")
    end

    it "allows overlap against a denied request" do
      TimeOffRequest.last.update_column(:status, TimeOffRequest.statuses[:denied])
      new_request = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 6.days, end_date: Date.current + 8.days)
      expect(new_request).to be_valid
    end

    it "allows non-overlapping dates for the same user" do
      non_overlapping = build(:time_off_request,
        user: user, time_off_type: time_off_type,
        start_date: Date.current + 20.days, end_date: Date.current + 22.days)
      expect(non_overlapping).to be_valid
    end
  end

  describe "#duration_days" do
    it "calculates the number of days inclusive" do
      request = build(:time_off_request,
        start_date: Date.new(2026, 5, 1), end_date: Date.new(2026, 5, 5))
      expect(request.duration_days).to eq(5)
    end
  end
end
