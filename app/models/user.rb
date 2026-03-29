class User < ApplicationRecord
  devise :database_authenticatable, :registerable, :recoverable, :rememberable, :validatable

  enum :role, { employee: 0, manager: 1, admin: 2 }

  belongs_to :department
  belongs_to :manager, class_name: "User", optional: true
  has_many   :direct_reports, class_name: "User", foreign_key: :manager_id, dependent: :nullify
  has_many   :time_off_requests, dependent: :destroy
  has_many   :approved_requests, class_name: "TimeOffRequest", foreign_key: :approved_by_id
  has_many   :approvals, foreign_key: :approver_id

  validates :first_name, :last_name, presence: true
  validates :role, presence: true
  validate  :manager_cannot_be_self

  scope :managers, -> { where(role: :manager) }
  scope :admins,   -> { where(role: :admin) }

  def full_name
    "#{first_name} #{last_name}"
  end

  def manages?(user)
    id == user.manager_id
  end

  private

  def manager_cannot_be_self
    errors.add(:manager_id, "cannot be yourself") if manager_id.present? && manager_id == id
  end
end
