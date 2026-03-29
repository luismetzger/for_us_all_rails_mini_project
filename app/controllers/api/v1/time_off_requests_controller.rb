module Api
  module V1
    class TimeOffRequestsController < BaseController
      before_action :set_request, only: [ :show, :update, :destroy, :approve, :deny ]

      def index
        requests = policy_scope(TimeOffRequest).includes(:user, :time_off_type)
        requests = requests.where(status: params[:status]) if params[:status].present?
        requests = requests.where(user_id: params[:user_id]) if params[:user_id].present?
        requests = requests.where("start_date >= ?", params[:from]) if params[:from].present?
        requests = requests.where("end_date <= ?", params[:to]) if params[:to].present?
        requests = requests.order(created_at: :desc)

        render json: {
          data: requests.map { |r| serialize_request(r)[:data] },
          meta: { total: requests.count }
        }
      end

      def show
        authorize @time_off_request
        render json: serialize_request(@time_off_request)
      end

      def create
        @time_off_request = current_user.time_off_requests.build(request_params)

        if @time_off_request.save
          TimeOffNotificationJob.perform_later(@time_off_request.id, "created")
          render json: serialize_request(@time_off_request), status: :created
        else
          render_validation_errors(@time_off_request)
        end
      end

      def update
        authorize @time_off_request
        if @time_off_request.update(request_params)
          render json: serialize_request(@time_off_request)
        else
          render_validation_errors(@time_off_request)
        end
      end

      def destroy
        authorize @time_off_request
        @time_off_request.destroy!
        head :no_content
      end

      def approve
        result = Approvals::ProcessDecision.new(
          time_off_request: @time_off_request,
          approver: current_user,
          decision: "approved",
          comment: params.dig(:approval, :comment)
        ).call

        if result.success?
          render json: serialize_request(result.request).merge(
            meta: { approval: serialize_approval(result.approval) }
          )
        else
          render json: { errors: [ { status: "422", detail: result.error } ] }, status: error_status(result.error)
        end
      end

      def deny
        result = Approvals::ProcessDecision.new(
          time_off_request: @time_off_request,
          approver: current_user,
          decision: "denied",
          comment: params.dig(:approval, :comment)
        ).call

        if result.success?
          render json: serialize_request(result.request).merge(
            meta: { approval: serialize_approval(result.approval) }
          )
        else
          render json: { errors: [ { status: "422", detail: result.error } ] }, status: error_status(result.error)
        end
      end

      private

      def set_request
        @time_off_request = TimeOffRequest.find(params[:id])
      end

      def request_params
        params.require(:time_off_request).permit(:time_off_type_id, :start_date, :end_date, :reason)
      end

      def policy_scope(scope)
        TimeOffRequestPolicy::Scope.new(current_user, scope).resolve
      end

      def authorize(record, query = nil)
        policy = TimeOffRequestPolicy.new(current_user, record)
        query ||= "#{action_name}?"
        raise Pundit::NotAuthorizedError unless policy.public_send(query)
      end

      def serialize_approval(approval)
        {
          previous_status: approval.previous_status,
          new_status: approval.new_status,
          comment: approval.comment,
          approver_id: approval.approver_id,
          created_at: approval.created_at
        }
      end

      def error_status(error_message)
        return :forbidden if error_message&.include?("Not authorized")
        :unprocessable_entity
      end
    end
  end
end
