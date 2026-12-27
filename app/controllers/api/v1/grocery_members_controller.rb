# frozen_string_literal: true

class Api::V1::GroceryMembersController < Api::V1::GroceryController
  rescue_from ActiveRecord::RecordNotUnique, with: :duplicate

  def index
    scope = list.grocery_members
    scope = scope.accepted unless list.user_id == Current.user.id
    page = records(scope.includes(:user).order(:id))
    respond({ members: page[:records].map { |member| serialize(member) }, pagination: page[:pagination] })
  end

  def create
    record = owned_list
    user = User.find_by!(nickname: params.expect(:nickname))
    member = record.grocery_members.create!(user: user)
    respond({ member: serialize(member) }, status: :created)
  end

  def destroy
    member = list.grocery_members.find(food_id(:id))
    raise Users::Errors::AccessDenied unless list.user_id == Current.user.id || member.user_id == Current.user.id

    member.destroy!
    head :no_content
  end

  private

  def serialize(member)
    { id: member.id, nickname: member.user.nickname, pending: member.accepted_at.nil? }
  end

  def duplicate
    render_validation_error(nickname: "Already invited or a member")
  end
end
