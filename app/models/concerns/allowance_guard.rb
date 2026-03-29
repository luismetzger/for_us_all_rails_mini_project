module AllowanceGuard
  extend ActiveSupport::Concern

  included do
    validate :within_annual_allowance, on: :create
  end

  private

  # Hook point for annual day-limit enforcement.
  #
  # To activate: query approved + pending days for this user/type/year
  # and compare against TimeOffType#default_allowance. Example:
  #
  #   used = TimeOffRequest.where(user_id: user_id, time_off_type_id: time_off_type_id)
  #            .where.not(status: :denied)
  #            .where("extract(year from start_date) = ?", start_date&.year)
  #            .sum { |r| r.duration_days }
  #   remaining = time_off_type&.default_allowance.to_i - used
  #   if remaining < duration_days
  #     errors.add(:base, "exceeds annual allowance (#{remaining} days remaining)")
  #   end
  #
  def within_annual_allowance
    # Stub: no enforcement yet. Uncomment logic above to activate.
  end
end
