class TimeOffRequestMailer < ApplicationMailer
  def request_created(request)
    @request = request
    @manager = request.user.manager
    mail(to: @manager.email, subject: "New time-off request from #{request.user.full_name}")
  end

  def request_status_changed(request, event)
    @request = request
    @event = event
    mail(to: request.user.email, subject: "Your time-off request has been #{event}")
  end
end
