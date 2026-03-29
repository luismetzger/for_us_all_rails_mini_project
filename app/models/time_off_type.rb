class TimeOffType < ApplicationRecord
  has_many :time_off_requests, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: true
  validates :default_allowance, numericality: { greater_than_or_equal_to: 0 }

  scope :active, -> { where(active: true) }
end
