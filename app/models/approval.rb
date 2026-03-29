class Approval < ApplicationRecord
  enum :previous_status, { pending: 0, approved: 1, denied: 2 }, prefix: :was
  enum :new_status,      { pending: 0, approved: 1, denied: 2 }, prefix: :now

  belongs_to :time_off_request
  belongs_to :approver, class_name: "User"

  validates :previous_status, :new_status, presence: true
  validate  :status_actually_changed

  before_update { raise ActiveRecord::ReadOnlyRecord }
  before_destroy { raise ActiveRecord::ReadOnlyRecord }

  private

  def status_actually_changed
    errors.add(:new_status, "must differ from previous status") if previous_status == new_status
  end
end
