require "active_record_cr"

ActiveRecord::Schema[8.1].define(version: 0) do

  create_table "academies", force: :cascade do |t|
    t.string "external_id", null: false
    t.string "juni_id"
    t.string "name", null: false
    t.string "first_name"
    t.string "last_name"
    t.string "email"
    t.string "lang"
    t.string "avatar"
    t.jsonb "address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "active_admin_comments", force: :cascade do |t|
    t.string "namespace"
    t.text "body"
    t.string "resource_type"
    t.bigint "resource_id"
    t.string "author_type"
    t.bigint "author_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "admin_users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "ar_internal_metadata", id: false, force: :cascade do |t|
    t.string "key", null: false
    t.string "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "coaches", force: :cascade do |t|
    t.string "external_id", null: false
    t.string "juni_id"
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "email"
    t.string "lang"
    t.string "avatar"
    t.string "academy_external_id"
    t.bigint "academy_id"
    t.jsonb "team_external_ids", default: [] of Int64
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "csp_configs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "csp_partners_configs", force: :cascade do |t|
    t.string "key", null: false
    t.jsonb "value", default: ::JSON.parse("{}")
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "download_partners", force: :cascade do |t|
    t.integer "partner_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "junistat_configs", force: :cascade do |t|
    t.string "key", null: false
    t.text "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "player_injuries", force: :cascade do |t|
    t.string "season"
    t.string "injury"
    t.date "from"
    t.date "until"
    t.integer "days_missed"
    t.integer "games_missed"
    t.integer "player_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "players", force: :cascade do |t|
    t.string "external_id", null: false
    t.string "juni_id"
    t.string "first_name", null: false
    t.string "last_name", null: false
    t.string "email"
    t.string "gender", default: "male"
    t.datetime "birthday"
    t.string "lang"
    t.string "avatar"
    t.string "academy_external_id"
    t.bigint "academy_id"
    t.jsonb "coach_external_ids", default: [] of Int64
    t.jsonb "team_external_ids", default: [] of Int64
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "priority_matches", force: :cascade do |t|
    t.integer "match_id", null: false
    t.string "filter_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "result_tags", force: :cascade do |t|
    t.string "tag", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "schema_migrations", id: false, force: :cascade do |t|
    t.string "version", null: false
  end

  create_table "sidekiq_pipeline_nodes", force: :cascade do |t|
    t.bigint "sidekiq_pipeline_id", null: false
    t.string "node_name", null: false
    t.integer "status", default: 0, null: false
    t.datetime "run_at"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "bid"
  end

  create_table "sidekiq_pipelines", force: :cascade do |t|
    t.string "pipeline_name", null: false
    t.integer "status", default: 0
    t.datetime "run_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "teams", force: :cascade do |t|
    t.string "external_id", null: false
    t.string "juni_id"
    t.string "name", null: false
    t.string "academy_external_id"
    t.bigint "academy_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "test_result_items", force: :cascade do |t|
    t.bigint "test_result_id", null: false
    t.string "result_tag", null: false
    t.decimal "value", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "test_results", force: :cascade do |t|
    t.string "juni_id", null: false
    t.string "test_tag", null: false
    t.string "player_external_id"
    t.string "player_juni_id"
    t.bigint "player_id"
    t.string "coach_external_id"
    t.string "coach_juni_id"
    t.bigint "coach_id"
    t.string "academy_external_id"
    t.string "academy_juni_id"
    t.bigint "academy_id"
    t.jsonb "environment"
    t.datetime "created_at_juni"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "test_tags", force: :cascade do |t|
    t.string "tag", null: false
    t.string "title", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.string "author"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "secret_notes", force: :cascade do |t|
    t.text "title"
    t.text "content"
    t.text "code"
  end

  create_table "posts", force: :cascade do |t|
    t.string "title", null: false
    t.text "body"
    t.bigint "views", default: 0, null: false
    t.float "score"
    t.decimal "rating"
    t.boolean "published", default: false, null: false
    t.datetime "published_at"
    t.jsonb "tags", default: [] of Int64
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "author_id"
    t.integer "comments_count", default: 0, null: false
  end

  create_table "authors", force: :cascade do |t|
    t.string "name", null: false
    t.string "email"
    t.text "bio"
    t.integer "age"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "profiles", force: :cascade do |t|
    t.bigint "author_id", null: false
    t.string "nickname"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "widgets", primary_key: "uid", force: :cascade do |t|
    t.string "name"
    t.integer "stock", default: 3
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", null: false
  end

  create_table "articles", force: :cascade do |t|
    t.string "title", null: false
  end

  create_table "articles_tags", id: false, force: :cascade do |t|
    t.bigint "article_id", null: false
    t.bigint "tag_id", null: false
  end

  create_table "pictures", force: :cascade do |t|
    t.string "imageable_type", null: false
    t.bigint "imageable_id", null: false
    t.string "caption"
  end

  create_table "gadgets", force: :cascade do |t|
    t.string "name"
    t.integer "lock_version", default: 0, null: false
  end

  create_table "vehicles", force: :cascade do |t|
    t.string "type"
    t.string "name"
    t.integer "wheels"
  end

  create_table "badges", force: :cascade do |t|
    t.string "name"
    t.integer "status"
    t.jsonb "settings"
    t.string "token"
  end

  create_table "prefs", force: :cascade do |t|
    t.string "name"
    t.text "settings"
    t.text "tags"
  end
end
