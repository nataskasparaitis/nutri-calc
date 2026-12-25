# frozen_string_literal: true

class Api::V1::Users::StorePreferencesController < Api::V1::Users::PrivateController
  def update
    choices = params.permit(:area, :channel, cards: [], stores: []).to_h
    return render_validation_error(base: "Check your store choices") unless Users::StorePreferences.valid?(choices)

    Current.user.update!(store_preferences: choices)
    head :no_content
  end

  def destroy
    Current.user.update!(store_preferences: nil)
    head :no_content
  end
end
