module DurationBasedRules
  extend ActiveSupport::Concern

  ELEVATED_APPROVAL_THRESHOLD = 5 # days

  # Returns true when the request duration exceeds the threshold,
  # signaling that additional approval may be required (e.g., admin
  # sign-off in addition to the direct manager).
  #
  # Usage in Approvals::ProcessDecision:
  #   if @request.requires_elevated_approval?
  #     # enforce stricter authorization or notify admin
  #   end
  def requires_elevated_approval?
    duration_days > ELEVATED_APPROVAL_THRESHOLD
  end
end
