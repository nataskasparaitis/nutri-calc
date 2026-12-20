# frozen_string_literal: true

class Users::Sessions::Serialize
  include Interactor::Initializer

  initialize_with_keyword_params :session, :current

  def run
    {
      id: session.id,
      current: session == current,
      created_at: session.created_at.iso8601,
      user_agent: session.user_agent,
      ip_address: session.ip_address
    }
  end
end
