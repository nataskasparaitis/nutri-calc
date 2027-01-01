# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2027_01_01_180000) do
  create_table "alternative_groups", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "name", null: false
    t.string "unit", null: false
    t.index ["name"], name: "index_alternative_groups_on_name", unique: true
  end

  create_table "alternatives", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "alternative_group_id", null: false
    t.string "brand", null: false
    t.string "review", null: false
    t.index ["alternative_group_id", "item_id"], name: "index_alternatives_on_alternative_group_id_and_item_id", unique: true
    t.index ["alternative_group_id"], name: "index_alternatives_on_alternative_group_id"
    t.index ["item_id"], name: "index_alternatives_on_item_id"
  end

  create_table "catalog_entries", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "catalog_run_id", null: false
    t.string "external_id", limit: 150, null: false
    t.json "payload", null: false
    t.string "outcome", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_run_id", "external_id"], name: "index_catalog_entries_on_catalog_run_id_and_external_id", unique: true
    t.index ["catalog_run_id", "outcome", "id"], name: "index_catalog_entries_on_catalog_run_id_and_outcome_and_id"
    t.index ["catalog_run_id"], name: "index_catalog_entries_on_catalog_run_id"
  end

  create_table "catalog_photos", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "url_key", limit: 64, null: false
    t.binary "fingerprint", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["url_key"], name: "index_catalog_photos_on_url_key", unique: true
  end

  create_table "catalog_runs", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "store_id", null: false
    t.bigint "user_id"
    t.string "operation", null: false
    t.boolean "dry_run", default: true, null: false
    t.string "state", default: "queued", null: false
    t.string "lease"
    t.string "failure"
    t.boolean "discovered", default: false, null: false
    t.integer "elapsed_ms", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["store_id", "state"], name: "index_catalog_runs_on_store_id_and_state"
    t.index ["store_id"], name: "index_catalog_runs_on_store_id"
    t.index ["user_id"], name: "index_catalog_runs_on_user_id"
  end

  create_table "catalog_snapshots", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "store_item_id", null: false
    t.json "recorded", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["item_id"], name: "index_catalog_snapshots_on_item_id", unique: true
    t.index ["store_item_id"], name: "index_catalog_snapshots_on_store_item_id"
  end

  create_table "diary_nutrition_gaps", primary_key: ["item_id", "food_log_entry_id"], charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "food_log_entry_id", null: false
    t.index ["food_log_entry_id"], name: "index_diary_nutrition_gaps_on_food_log_entry_id"
  end

  create_table "favorite_items", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "item_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["item_id"], name: "idx_item_id"
    t.index ["user_id", "item_id"], name: "idx_user_id_item_id", unique: true
  end

  create_table "favorite_recipes", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "recipe_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["recipe_id"], name: "index_favorite_recipes_on_recipe_id"
    t.index ["user_id", "recipe_id"], name: "index_favorite_recipes_on_user_id_and_recipe_id", unique: true
  end

  create_table "food_log_copies", charset: "utf8mb4", collation: "utf8mb4_bin", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "request_key", limit: 100, null: false
    t.string "operation", null: false
    t.json "entry_ids", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "request_key"], name: "index_food_log_copies_on_user_id_and_request_key", unique: true
  end

  create_table "food_log_entries", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "item_id"
    t.bigint "recipe_id"
    t.decimal "grams", precision: 7, scale: 2
    t.date "eaten_on", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.json "nutrition_snapshot", null: false
    t.string "meal", limit: 12
    t.bigint "food_log_copy_id"
    t.decimal "millilitres", precision: 7, scale: 2
    t.decimal "batch_fraction", precision: 3, scale: 2
    t.decimal "portions", precision: 7, scale: 2
    t.index ["food_log_copy_id"], name: "index_food_log_entries_on_food_log_copy_id"
    t.index ["item_id"], name: "idx_item_id"
    t.index ["recipe_id"], name: "idx_recipe_id"
    t.index ["user_id", "eaten_on"], name: "idx_user_id_eaten_on"
    t.check_constraint "(((((`grams` is not null) + (`millilitres` is not null)) + (`batch_fraction` is not null)) + (`portions` is not null)) = 1) and ((`batch_fraction` is null) or ((`recipe_id` is not null) and (`batch_fraction` > 0) and (`batch_fraction` <= 1))) and ((`portions` is null) or ((`item_id` is not null) and (`portions` > 0)))", name: "one_portion_measure"
  end

  create_table "grocery_comments", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "grocery_item_id", null: false
    t.bigint "user_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["grocery_item_id"], name: "index_grocery_comments_on_grocery_item_id"
    t.index ["user_id"], name: "index_grocery_comments_on_user_id"
  end

  create_table "grocery_items", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "grocery_list_id", null: false
    t.string "name", null: false
    t.boolean "purchased", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "item_id"
    t.bigint "alternative_group_id"
    t.decimal "quantity", precision: 9, scale: 2
    t.string "unit"
    t.datetime "removed_at"
    t.bigint "checked_by_id"
    t.bigint "grocery_trip_id"
    t.index ["alternative_group_id"], name: "index_grocery_items_on_alternative_group_id"
    t.index ["checked_by_id"], name: "index_grocery_items_on_checked_by_id"
    t.index ["grocery_list_id", "grocery_trip_id", "checked_by_id"], name: "index_groceries_for_checkout"
    t.index ["grocery_list_id"], name: "index_grocery_items_on_grocery_list_id"
    t.index ["grocery_trip_id"], name: "index_grocery_items_on_grocery_trip_id"
    t.index ["item_id"], name: "index_grocery_items_on_item_id"
    t.index ["removed_at"], name: "index_grocery_items_on_removed_at"
  end

  create_table "grocery_lists", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_grocery_lists_on_user_id"
  end

  create_table "grocery_members", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "grocery_list_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "accepted_at"
    t.index ["grocery_list_id", "user_id"], name: "index_grocery_members_on_grocery_list_id_and_user_id", unique: true
    t.index ["grocery_list_id"], name: "index_grocery_members_on_grocery_list_id"
    t.index ["user_id"], name: "index_grocery_members_on_user_id"
  end

  create_table "grocery_trips", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "grocery_list_id", null: false
    t.bigint "buyer_id"
    t.integer "item_count", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["buyer_id"], name: "index_grocery_trips_on_buyer_id"
    t.index ["grocery_list_id", "id"], name: "index_grocery_trips_on_grocery_list_id_and_id"
    t.index ["grocery_list_id"], name: "index_grocery_trips_on_grocery_list_id"
  end

  create_table "import_rows", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "retail_import_id", null: false
    t.string "url", limit: 2048, null: false
    t.string "state", default: "pending", null: false
    t.json "proposal"
    t.json "evidence"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["retail_import_id"], name: "index_import_rows_on_retail_import_id"
  end

  create_table "item_prices", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "store_item_id", null: false
    t.integer "price_cents"
    t.integer "discount_price_cents"
    t.integer "advertised_price_cents"
    t.boolean "available", default: true, null: false
    t.datetime "checked_at", null: false
    t.datetime "valid_from"
    t.datetime "valid_until"
    t.string "loyalty"
    t.string "coupon"
    t.integer "buy"
    t.integer "pay"
    t.integer "limit_packs"
    t.json "package"
    t.string "store_terms"
    t.index ["store_item_id", "checked_at"], name: "index_item_prices_on_store_item_id_and_checked_at", unique: true
    t.index ["store_item_id"], name: "index_item_prices_on_store_item_id"
  end

  create_table "items", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "creator_id"
    t.string "image_url", limit: 2048, collation: "utf8mb4_bin"
    t.string "name", limit: 191, null: false
    t.decimal "calories_per_100g", precision: 5, scale: 2
    t.decimal "fat_per_100g", precision: 5, scale: 2
    t.decimal "carbohydrate_per_100g", precision: 5, scale: 2
    t.decimal "protein_per_100g", precision: 5, scale: 2
    t.decimal "salt_per_100g", precision: 5, scale: 2
    t.datetime "deleted_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.virtual "active", type: :integer, limit: 1, as: "if((`deleted_at` is null),1,NULL)"
    t.string "serving_name", limit: 60
    t.decimal "serving_grams", precision: 7, scale: 2
    t.string "barcode", limit: 14
    t.virtual "gtin", type: :string, limit: 14, as: "lpad(`barcode`,14,_utf8mb4'0')"
    t.decimal "package_weight_grams", precision: 9, scale: 2
    t.decimal "package_volume_ml", precision: 9, scale: 2
    t.integer "package_count"
    t.decimal "calories_per_100ml", precision: 5, scale: 2
    t.decimal "fat_per_100ml", precision: 5, scale: 2
    t.decimal "carbohydrate_per_100ml", precision: 5, scale: 2
    t.decimal "protein_per_100ml", precision: 5, scale: 2
    t.decimal "salt_per_100ml", precision: 5, scale: 2
    t.json "nutrition_estimate"
    t.string "category", limit: 32, null: false
    t.json "additional_servings"
    t.json "nutrition_source"
    t.decimal "serving_millilitres", precision: 7, scale: 2
    t.string "restaurant", limit: 80
    t.string "menu_url", limit: 512
    t.string "menu_note"
    t.decimal "calories_per_portion", precision: 6, scale: 2
    t.decimal "protein_per_portion", precision: 6, scale: 2
    t.decimal "carbohydrate_per_portion", precision: 6, scale: 2
    t.decimal "fat_per_portion", precision: 6, scale: 2
    t.decimal "salt_per_portion", precision: 6, scale: 2
    t.index ["category", "deleted_at", "name", "id"], name: "index_items_on_category_and_deleted_at_and_name_and_id"
    t.index ["category", "deleted_at", "restaurant"], name: "index_items_on_category_and_deleted_at_and_restaurant"
    t.index ["creator_id"], name: "fk_items_creator_id"
    t.index ["gtin", "active"], name: "idx_gtin_active", unique: true
    t.index ["menu_url"], name: "index_items_on_menu_url", unique: true
    t.index ["name", "active"], name: "idx_name_active", unique: true
    t.check_constraint "(`serving_grams` is null) or (`serving_millilitres` is null)", name: "one_serving_unit"
  end

  create_table "listing_reviews", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "store_id", null: false
    t.string "external_id", limit: 150, null: false
    t.bigint "user_id"
    t.bigint "item_id"
    t.string "decision", null: false
    t.bigint "import_row_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["import_row_id"], name: "index_listing_reviews_on_import_row_id"
    t.index ["item_id"], name: "index_listing_reviews_on_item_id"
    t.index ["store_id", "external_id", "id"], name: "index_listing_reviews_on_store_id_and_external_id_and_id"
    t.index ["store_id"], name: "index_listing_reviews_on_store_id"
    t.index ["user_id"], name: "index_listing_reviews_on_user_id"
  end

  create_table "nutrition_matches", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "item_id", null: false
    t.bigint "reviewer_id"
    t.string "fingerprint", limit: 64, null: false
    t.string "state", null: false
    t.string "reason", null: false
    t.string "source", null: false
    t.text "source_name", null: false
    t.text "source_url", null: false
    t.json "baseline", null: false
    t.json "proposed", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fingerprint"], name: "index_nutrition_matches_on_fingerprint", unique: true
    t.index ["item_id"], name: "index_nutrition_matches_on_item_id"
    t.index ["reviewer_id"], name: "index_nutrition_matches_on_reviewer_id"
    t.index ["state", "id"], name: "index_nutrition_matches_on_state_and_id"
  end

  create_table "photo_index_failures", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "url_key", limit: 64, null: false
    t.string "source", null: false
    t.index ["url_key"], name: "index_photo_index_failures_on_url_key", unique: true
  end

  create_table "photo_index_runs", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "state", default: "completed", null: false
    t.string "lease"
    t.boolean "retrying", default: false, null: false
    t.json "stores", null: false
    t.integer "unsupported", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "price_notifications", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "price_watch_id", null: false
    t.json "offer", null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["price_watch_id"], name: "index_price_notifications_on_price_watch_id"
  end

  create_table "price_watches", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "item_id"
    t.bigint "alternative_group_id"
    t.bigint "store_id"
    t.string "area", limit: 100
    t.string "unit", null: false
    t.integer "target_cents"
    t.string "cards", default: "", null: false
    t.string "coupons", default: "", null: false
    t.boolean "paused", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["alternative_group_id"], name: "index_price_watches_on_alternative_group_id"
    t.index ["item_id"], name: "index_price_watches_on_item_id"
    t.index ["store_id"], name: "index_price_watches_on_store_id"
    t.index ["user_id"], name: "index_price_watches_on_user_id"
  end

  create_table "recipe_items", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "recipe_id", null: false
    t.bigint "item_id", null: false
    t.decimal "grams", precision: 7, scale: 2
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.decimal "millilitres", precision: 7, scale: 2
    t.json "measure"
    t.index ["item_id"], name: "idx_item_id"
    t.index ["recipe_id", "item_id"], name: "idx_recipe_id_item_id", unique: true
    t.check_constraint "(`grams` is null) <> (`millilitres` is null)", name: "one_ingredient_measure"
  end

  create_table "recipes", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", limit: 191, null: false
    t.datetime "deleted_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.virtual "active", type: :integer, limit: 1, as: "if((`deleted_at` is null),1,NULL)"
    t.decimal "cooked_weight_grams", precision: 7, scale: 2
    t.string "serving_name", limit: 60
    t.decimal "serving_grams", precision: 7, scale: 2
    t.text "description"
    t.string "visibility", limit: 7, default: "private", null: false
    t.string "image_url", limit: 2048, collation: "utf8mb4_bin"
    t.string "category", limit: 32
    t.index ["category", "visibility", "deleted_at"], name: "index_recipes_on_category_and_visibility_and_deleted_at"
    t.index ["user_id", "name", "active"], name: "idx_user_id_name_active", unique: true
    t.index ["visibility", "deleted_at", "id"], name: "index_recipes_on_visibility_and_deleted_at_and_id"
  end

  create_table "retail_imports", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "store_id", null: false
    t.string "url", limit: 2048, null: false
    t.integer "max_products", null: false
    t.string "state", default: "queued", null: false
    t.boolean "complete", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["store_id"], name: "index_retail_imports_on_store_id"
    t.index ["user_id"], name: "index_retail_imports_on_user_id"
  end

  create_table "sessions", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address", limit: 45
    t.string "user_agent"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["user_id"], name: "idx_user_id"
  end

  create_table "store_items", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "store_id", null: false
    t.bigint "item_id"
    t.string "external_id", limit: 150, null: false
    t.string "original_name", null: false
    t.string "source_url", limit: 2048, null: false
    t.string "barcode", limit: 14
    t.decimal "package_weight_grams", precision: 9, scale: 2
    t.decimal "package_volume_ml", precision: 9, scale: 2
    t.integer "package_count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "failed_at"
    t.string "failure"
    t.index ["item_id"], name: "index_store_items_on_item_id"
    t.index ["store_id", "external_id"], name: "index_store_items_on_store_id_and_external_id", unique: true
    t.index ["store_id"], name: "index_store_items_on_store_id"
  end

  create_table "stores", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "source", limit: 32, null: false
    t.string "area", limit: 100, default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "last_attempt_at"
    t.datetime "last_success_at"
    t.datetime "last_failure_at"
    t.datetime "next_check_at"
    t.bigint "refresh_cursor", default: 0, null: false
    t.index ["source", "area"], name: "index_stores_on_source_and_area", unique: true
  end

  create_table "users", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.string "email", limit: 254, null: false
    t.string "nickname", limit: 191, null: false
    t.string "password_digest", limit: 191, null: false, collation: "utf8mb4_bin"
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.json "nutrition_goals"
    t.json "store_preferences"
    t.index ["email"], name: "idx_email", unique: true
    t.index ["nickname"], name: "idx_nickname", unique: true
  end

  create_table "watch_states", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "price_watch_id", null: false
    t.bigint "store_item_id", null: false
    t.datetime "checked_at", null: false
    t.boolean "qualified", null: false
    t.index ["price_watch_id", "store_item_id"], name: "index_watch_states_on_price_watch_id_and_store_item_id", unique: true
    t.index ["price_watch_id"], name: "index_watch_states_on_price_watch_id"
    t.index ["store_item_id"], name: "index_watch_states_on_store_item_id"
  end

  create_table "weight_entries", charset: "utf8mb4", collation: "utf8mb4_unicode_ci", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.date "measured_on", null: false
    t.decimal "kilograms", precision: 7, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "measured_on"], name: "index_weight_entries_on_user_id_and_measured_on", unique: true
  end

  add_foreign_key "alternatives", "alternative_groups", on_delete: :cascade
  add_foreign_key "alternatives", "items"
  add_foreign_key "catalog_entries", "catalog_runs"
  add_foreign_key "catalog_runs", "stores"
  add_foreign_key "catalog_runs", "users", on_delete: :nullify
  add_foreign_key "catalog_snapshots", "items", on_delete: :cascade
  add_foreign_key "catalog_snapshots", "store_items", on_delete: :cascade
  add_foreign_key "diary_nutrition_gaps", "food_log_entries", on_delete: :cascade
  add_foreign_key "favorite_items", "items", name: "fk_favorite_items_item_id", on_delete: :cascade
  add_foreign_key "favorite_items", "users", name: "fk_favorite_items_user_id", on_delete: :cascade
  add_foreign_key "favorite_recipes", "recipes", on_delete: :cascade
  add_foreign_key "favorite_recipes", "users", on_delete: :cascade
  add_foreign_key "food_log_copies", "users", on_delete: :cascade
  add_foreign_key "food_log_entries", "food_log_copies", on_delete: :nullify
  add_foreign_key "food_log_entries", "items", name: "fk_food_log_entries_item_id"
  add_foreign_key "food_log_entries", "recipes", name: "fk_food_log_entries_recipe_id", on_delete: :cascade
  add_foreign_key "food_log_entries", "users", name: "fk_food_log_entries_user_id", on_delete: :cascade
  add_foreign_key "grocery_comments", "grocery_items", on_delete: :cascade
  add_foreign_key "grocery_comments", "users", on_delete: :cascade
  add_foreign_key "grocery_items", "alternative_groups", on_delete: :nullify
  add_foreign_key "grocery_items", "grocery_lists", on_delete: :cascade
  add_foreign_key "grocery_items", "grocery_trips", on_delete: :cascade
  add_foreign_key "grocery_items", "items"
  add_foreign_key "grocery_items", "users", column: "checked_by_id", on_delete: :nullify
  add_foreign_key "grocery_lists", "users", on_delete: :cascade
  add_foreign_key "grocery_members", "grocery_lists", on_delete: :cascade
  add_foreign_key "grocery_members", "users", on_delete: :cascade
  add_foreign_key "grocery_trips", "grocery_lists", on_delete: :cascade
  add_foreign_key "grocery_trips", "users", column: "buyer_id", on_delete: :nullify
  add_foreign_key "import_rows", "retail_imports", on_delete: :cascade
  add_foreign_key "item_prices", "store_items", on_delete: :cascade
  add_foreign_key "items", "users", column: "creator_id", name: "fk_items_creator_id", on_delete: :nullify
  add_foreign_key "listing_reviews", "import_rows", on_delete: :nullify
  add_foreign_key "listing_reviews", "items"
  add_foreign_key "listing_reviews", "stores"
  add_foreign_key "listing_reviews", "users", on_delete: :nullify
  add_foreign_key "nutrition_matches", "items", on_delete: :cascade
  add_foreign_key "nutrition_matches", "users", column: "reviewer_id", on_delete: :nullify
  add_foreign_key "price_notifications", "price_watches", on_delete: :cascade
  add_foreign_key "price_watches", "alternative_groups", on_delete: :cascade
  add_foreign_key "price_watches", "items"
  add_foreign_key "price_watches", "stores"
  add_foreign_key "price_watches", "users", on_delete: :cascade
  add_foreign_key "recipe_items", "items", name: "fk_recipe_items_item_id"
  add_foreign_key "recipe_items", "recipes", name: "fk_recipe_items_recipe_id", on_delete: :cascade
  add_foreign_key "recipes", "users", name: "fk_recipes_user_id", on_delete: :cascade
  add_foreign_key "retail_imports", "stores"
  add_foreign_key "retail_imports", "users", on_delete: :cascade
  add_foreign_key "sessions", "users", name: "fk_sessions_user_id", on_delete: :cascade
  add_foreign_key "store_items", "items"
  add_foreign_key "store_items", "stores"
  add_foreign_key "watch_states", "price_watches", on_delete: :cascade
  add_foreign_key "watch_states", "store_items", on_delete: :cascade
  add_foreign_key "weight_entries", "users", on_delete: :cascade
end
