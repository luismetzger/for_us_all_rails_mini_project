class ApplicationMailer < ActionMailer::Base
  default from: "notifications@timeoff.dev"
  layout "mailer"
end
