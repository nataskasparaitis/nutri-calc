# frozen_string_literal: true

class Api::V1::GroceryInvitationsController < Api::V1::GroceryController
  def index
    page = records(invitations.includes(grocery_list: :user).order(id: :desc))
    rows = page[:records].map do |invite|
      { id: invite.id, name: invite.grocery_list.name, owner: invite.grocery_list.user.nickname }
    end
    respond({ invitations: rows, pagination: page[:pagination] })
  end

  def update
    raise ActionController::ParameterMissing, :accept unless params[:accept] == true

    invite = GroceryMember.transaction do
      invitations.lock.find(food_id(:id)).tap { |member| member.update!(accepted_at: Time.current) }
    end
    respond({ list_id: invite.grocery_list_id })
  end

  def destroy
    GroceryMember.transaction { invitations.lock.find(food_id(:id)).destroy! }
    head :no_content
  end

  private

  def invitations
    GroceryMember.pending.where(user: Current.user)
  end
end
