# frozen_string_literal: true

class Api::V1::Users::ExportsController < Api::V1::Users::PrivateController
  def show
    response.headers["Cache-Control"] = "no-store"
    response.headers["Content-Disposition"] = 'attachment; filename="nutri-calc.json"'
    render json: { code: Api::ResponseCodes::OK, export: Users::Export.for(user: Current.user) }
  end
end
