class ApiDocsController < ApplicationController
  skip_before_action :authenticate_user!

  def index
    render layout: false
  end

  def spec
    send_file Rails.root.join("docs/openapi.yaml"), type: "application/x-yaml", disposition: "inline"
  end
end
