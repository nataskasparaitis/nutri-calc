# frozen_string_literal: true

class Users::Export
  include Interactor::Initializer

  initialize_with_keyword_params :user

  def run
    User.transaction do
      user.reload
      {
        profile: Users::Serialize.for(user: user),
        nutrition_goals: user.nutrition_goals || {},
        recipes: recipes,
        grocery_lists: owned_lists,
        grocery_trips: trips,
        grocery_memberships: GroceryMember.accepted.where(user: user).order(:id).pluck(:grocery_list_id),
        grocery_comments: comments,
        price_watches: watches.as_json(except: :user_id),
        price_notifications: PriceNotification.where(price_watch: watches).order(:id).as_json,
        food_log_entries: food_log_entries,
        favorite_items: user.favorite_items.includes(:item).order(:id).map { |favorite| Items::Serialize.for(item: favorite.item) },
        favorite_recipe_ids: user.favorite_recipes.where(recipe: Recipe.visible_to(user)).order(:id).pluck(:recipe_id),
        weight_entries: user.weight_entries.order(:measured_on).map { |entry| Users::WeightEntries::Serialize.for(entry: entry) },
        created_items: user.created_items.order(:id).map { |item| Items::Serialize.for(item: item).merge(deleted_at: item.deleted_at) }
      }
    end
  end

  private

  def owned_lists
    GroceryList.where(user: user).includes(:grocery_items).order(:id).map do |list|
      items = list.grocery_items.sort_by(&:id).map { |line| line.attributes.except("checked_by_id", "grocery_trip_id") }
      list.attributes.except("user_id").merge("items" => items)
    end
  end

  def trips
    GroceryTrip.where(buyer: user, grocery_list: GroceryList.accessible(user)).includes(:grocery_items).order(:id).map do |trip|
      items = trip.grocery_items.sort_by(&:id).map { |line| line.attributes.slice("name", "unit", "quantity") }
      { grocery_list_id: trip.grocery_list_id, completed_at: trip.created_at, items: items }
    end
  end

  def comments
    visible_items = GroceryItem.where(removed_at: nil, grocery_list: GroceryList.accessible(user))
    GroceryComment.where(user: user, grocery_item: visible_items).order(:id).as_json(except: :user_id)
  end

  def watches
    PriceWatch.where(user: user).order(:id)
  end

  def recipes
    user.recipes.includes(recipe_items: :item).order(:id).map do |recipe|
      ingredients = recipe.recipe_items.sort_by(&:id).map do |ingredient|
        Users::Recipes::RecipeItems::Serialize.for(recipe_item: ingredient)
      end
      Users::Recipes::Serialize.for(recipe: recipe).merge(recipe_items: ingredients, deleted_at: recipe.deleted_at)
    end
  end

  def food_log_entries
    user.food_log_entries.preload(:item, recipe: { recipe_items: :item }).order(:eaten_on, :id).map do |entry|
      Users::FoodLogEntries::Serialize.for(entry: entry).merge(nutrition_snapshot: entry.nutrition_snapshot)
    end
  end
end
