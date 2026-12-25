# frozen_string_literal: true

class Api::V1::Users::WeightEntriesController < Api::V1::Users::PrivateController
  def index
    entries = Current.user.weight_entries.order(:measured_on)
    entries = entries.where(measured_on: calendar_date(:measured_on)) if params.key?(:measured_on)
    page = Paginate.for(
      scope: entries,
      page: params.permit(:page)[:page], per_page: params.permit(:per_page)[:per_page]
    )
    render json: {
      code: Api::ResponseCodes::OK, pagination: page[:pagination],
      weight_entries: page[:records].map { |entry| Users::WeightEntries::Serialize.for(entry: entry) }
    }
  end

  def create
    save_entry(nil, :created)
  end

  def update
    save_entry(params.expect(:id), :ok)
  end

  def destroy
    Current.user.weight_entries.find(params.expect(:id)).destroy!
    head :no_content
  end

  private

  def save_entry(id, status)
    attributes = {}
    attributes[:kilograms] = positive_amount(:kilograms) if params.key?(:kilograms)
    attributes[:measured_on] = calendar_date(:measured_on) if params.key?(:measured_on)
    raise ActionController::ParameterMissing, :weight_entry if attributes.empty?

    entry = Users::WeightEntries::Save.for(user: Current.user, id: id, attributes: attributes)
    render json: {
      code: Api::ResponseCodes::OK, weight_entry: Users::WeightEntries::Serialize.for(entry: entry)
    }, status: status
  end
end
