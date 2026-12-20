# frozen_string_literal: true

class Api::V1::Users::SessionsController < Api::V1::Users::PrivateController
  def index
    page = Paginate.for(
      scope: Current.user.sessions.order(id: :desc),
      page: params.permit(:page)[:page], per_page: params.permit(:per_page)[:per_page]
    )
    sessions = page[:records].map do |session|
      Users::Sessions::Serialize.for(session: session, current: Current.session)
    end
    response.headers["Cache-Control"] = "no-store"
    render json: { code: Api::ResponseCodes::OK, sessions: sessions, pagination: page[:pagination] }
  end

  def destroy
    session = Current.user.sessions.find(params.expect(:id))
    session == Current.session ? terminate_session : session.destroy!
    head :no_content
  end

  def destroy_all
    Session.where(user: Current.user).delete_all
    cookies.delete(:session_id)
    head :no_content
  end
end
