class TimeOffRequestsController < ApplicationController
  before_action :set_request, only: [ :show, :edit, :update, :destroy ]

  def index
    @requests = policy_scope.includes(:user, :time_off_type).order(created_at: :desc)
    @requests = @requests.where(status: params[:status]) if params[:status].present?
  end

  def show
    authorize_request!(:show?)
  end

  def new
    @time_off_request = TimeOffRequest.new
  end

  def create
    @time_off_request = current_user.time_off_requests.build(request_params)
    if @time_off_request.save
      TimeOffNotificationJob.perform_later(@time_off_request.id, "created")
      redirect_to @time_off_request, notice: "Time off request was successfully created."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    authorize_request!(:update?)
  end

  def update
    authorize_request!(:update?)
    if @time_off_request.update(request_params)
      redirect_to @time_off_request, notice: "Time off request was successfully updated."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    authorize_request!(:destroy?)
    @time_off_request.destroy!
    redirect_to time_off_requests_path, notice: "Time off request was cancelled."
  end

  private

  def set_request
    @time_off_request = TimeOffRequest.find(params[:id])
  end

  def request_params
    params.require(:time_off_request).permit(:time_off_type_id, :start_date, :end_date, :reason)
  end

  def policy_scope
    TimeOffRequestPolicy::Scope.new(current_user, TimeOffRequest).resolve
  end

  def authorize_request!(query)
    policy = TimeOffRequestPolicy.new(current_user, @time_off_request)
    raise Pundit::NotAuthorizedError unless policy.public_send(query)
  end
end
