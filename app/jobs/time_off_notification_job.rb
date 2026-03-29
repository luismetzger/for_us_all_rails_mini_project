class TimeOffNotificationJob < ApplicationJob
  queue_as :notifications

  def perform(time_off_request_id, event)
    request = TimeOffRequest.find(time_off_request_id)

    case event
    when "created"
      if request.user.manager.present?
        TimeOffRequestMailer.request_created(request).deliver_now
      end
    when "approved", "denied"
      TimeOffRequestMailer.request_status_changed(request, event).deliver_now
    end
  end
end
