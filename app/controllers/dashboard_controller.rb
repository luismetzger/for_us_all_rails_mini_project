class DashboardController < ApplicationController
  def index
    @my_requests = current_user.time_off_requests.includes(:time_off_type).order(created_at: :desc).limit(5)

    if current_user.manager?
      @pending_approvals = TimeOffRequest.pending
        .where(user_id: current_user.direct_reports.select(:id))
        .includes(:user, :time_off_type)
        .order(created_at: :desc)
    elsif current_user.admin?
      @pending_approvals = TimeOffRequest.pending
        .includes(:user, :time_off_type)
        .order(created_at: :desc)
    end
  end
end
