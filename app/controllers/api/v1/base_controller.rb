module Api
  module V1
    class BaseController < ApplicationController
      skip_before_action :verify_authenticity_token
      skip_before_action :authenticate_user!
      before_action :authenticate_api_user!

      rescue_from ActiveRecord::RecordNotFound, with: :not_found

      private

      def authenticate_api_user!
        unless user_signed_in?
          render json: { errors: [ { status: "401", detail: "Not authenticated" } ] }, status: :unauthorized
        end
      end

      def not_found
        render json: { errors: [ { status: "404", detail: "Record not found" } ] }, status: :not_found
      end

      def render_validation_errors(record)
        errors = record.errors.map do |error|
          {
            status: "422",
            source: { pointer: "/#{error.attribute}" },
            detail: error.full_message
          }
        end
        render json: { errors: errors }, status: :unprocessable_entity
      end

      def serialize_request(req)
        {
          data: {
            id: req.id,
            type: "time_off_request",
            attributes: {
              start_date: req.start_date,
              end_date: req.end_date,
              status: req.status,
              reason: req.reason,
              approved_at: req.approved_at,
              created_at: req.created_at
            },
            relationships: {
              user: { data: { id: req.user_id, type: "user" } },
              time_off_type: { data: { id: req.time_off_type_id, type: "time_off_type" } },
              approver: { data: req.approved_by_id ? { id: req.approved_by_id, type: "user" } : nil }
            }
          }
        }
      end
    end
  end
end
