# frozen_string_literal: true

class Api::V1::PriceNotificationsController < Api::V1::CatalogController
  def index
    page = Paginate.for(scope: inbox.order(id: :desc), page: params[:page], per_page: params[:per_page])
    respond({ notifications: Pricing::Inbox.new(page[:records]).call, pagination: page[:pagination] })
  end

  def update
    notification = inbox.find(food_id(:id))
    notification.update!(read_at: notification.read_at || Time.current)
    respond({ notification: notification })
  end

  private

  def inbox
    PriceNotification.where(price_watch: PriceWatch.where(user: Current.user))
  end
end
