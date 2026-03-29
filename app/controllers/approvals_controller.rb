class ApprovalsController < ApplicationController
  before_action :set_request, only: [ :approve, :deny ]

  def index
    if current_user.admin?
      @pending_requests = TimeOffRequest.pending.includes(:user, :time_off_type).order(created_at: :desc)
    elsif current_user.manager?
      @pending_requests = TimeOffRequest.pending
        .where(user_id: current_user.direct_reports.select(:id))
        .includes(:user, :time_off_type)
        .order(created_at: :desc)
    else
      redirect_to root_path, alert: "You are not authorized to view approvals."
    end
  end

  def approve
    result = Approvals::ProcessDecision.new(
      time_off_request: @time_off_request,
      approver: current_user,
      decision: "approved",
      comment: params[:comment]
    ).call

    if result.success?
      redirect_to approvals_path, notice: "Request approved."
    else
      redirect_to approvals_path, alert: result.error
    end
  end

  def deny
    result = Approvals::ProcessDecision.new(
      time_off_request: @time_off_request,
      approver: current_user,
      decision: "denied",
      comment: params[:comment]
    ).call

    if result.success?
      redirect_to approvals_path, notice: "Request denied."
    else
      redirect_to approvals_path, alert: result.error
    end
  end

  private

  def set_request
    @time_off_request = TimeOffRequest.find(params[:id])
  end
end
