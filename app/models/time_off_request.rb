class TimeOffRequest < ApplicationRecord
  include AllowanceGuard
  include DurationBasedRules

  enum :status, { pending: 0, approved: 1, denied: 2 }

  belongs_to :user
  belongs_to :time_off_type
  belongs_to :approver, class_name: "User", foreign_key: :approved_by_id, optional: true
  has_many   :approvals, dependent: :destroy

  validates :start_date, :end_date, presence: true
  validates :reason, length: { maximum: 1000 }
  validate  :end_date_after_start_date
  validate  :start_date_not_in_past, on: :create
  validate  :no_overlapping_requests

  scope :for_user, ->(user) { where(user: user) }
  scope :overlapping, ->(start_d, end_d) { where("start_date <= ? AND end_date >= ?", end_d, start_d) }

  def duration_days
    return 0 unless start_date && end_date
    (end_date - start_date).to_i + 1
  end

  private

  def end_date_after_start_date
    return unless start_date && end_date
    errors.add(:end_date, "must be on or after start date") if end_date < start_date
  end

  def start_date_not_in_past
    return unless start_date
    errors.add(:start_date, "cannot be in the past") if start_date < Date.current
  end

  def no_overlapping_requests
    return unless user_id && start_date && end_date
    scope = TimeOffRequest.where(user_id: user_id)
                          .where.not(status: :denied)
                          .where("start_date <= ? AND end_date >= ?", end_date, start_date)
    scope = scope.where.not(id: id) if persisted?
    errors.add(:base, "overlaps with an existing request") if scope.exists?
  end
end
