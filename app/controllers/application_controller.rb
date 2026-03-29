class ApplicationController < ActionController::Base
  include Pundit::Authorization

  before_action :authenticate_user!

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  def user_not_authorized
    respond_to do |format|
      format.html { redirect_back(fallback_location: root_path, alert: "You are not authorized to perform this action.") }
      format.json { render json: { errors: [{ status: "403", detail: "Not authorized" }] }, status: :forbidden }
    end
  end
end
