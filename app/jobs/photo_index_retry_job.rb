# frozen_string_literal: true

class PhotoIndexRetryJob < ApplicationJob
  def perform(token, user_id)
    run = PhotoIndexRun.current
    run.claim!(token)
    unless User.exists?(id: user_id, admin: true)
      run.finish!(token, "interrupted")
      return
    end

    Catalog::PhotoIndex.retry_failed(token)
  rescue PhotoIndexRun::Replaced
    # Another worker has already claimed this job or reclaimed a stale run.
    nil
  end
end
