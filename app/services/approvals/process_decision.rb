module Approvals
  class ProcessDecision
    Result = Struct.new(:success?, :request, :approval, :error, keyword_init: true)

    def initialize(time_off_request:, approver:, decision:, comment: nil)
      @request  = time_off_request
      @approver = approver
      @decision = decision.to_s
      @comment  = comment
    end

    def call
      validate_decision!
      validate_pending!
      validate_authorization!

      ActiveRecord::Base.transaction do
        previous = @request.status
        @request.update!(
          status: @decision,
          approved_by_id: @approver.id,
          approved_at: Time.current
        )

        approval = Approval.create!(
          time_off_request: @request,
          approver: @approver,
          previous_status: previous,
          new_status: @decision,
          comment: @comment
        )

        TimeOffNotificationJob.perform_later(@request.id, @decision)

        Result.new(success?: true, request: @request, approval: approval)
      end
    rescue ActiveRecord::RecordInvalid => e
      Result.new(success?: false, request: @request, error: e.message)
    rescue ArgumentError => e
      Result.new(success?: false, request: @request, error: e.message)
    end

    private

    def validate_decision!
      raise ArgumentError, "Decision must be 'approved' or 'denied'" unless %w[approved denied].include?(@decision)
    end

    def validate_pending!
      raise ArgumentError, "Request is not in pending status" unless @request.pending?
    end

    def validate_authorization!
      return if @approver.admin?
      return if @approver.manager? && @approver.manages?(@request.user)
      raise ArgumentError, "Not authorized to #{@decision == 'approved' ? 'approve' : 'deny'} this request"
    end
  end
end
