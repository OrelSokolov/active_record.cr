# Fixture schema for scopes_spec — the db/schema.cr format (Rails schema.rb
# syntax) the dumper writes; parsed line-wise by codegen_runner.
ActiveRecord::Schema[8.1].define(version: 0) do
  create_table "users", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at"
  end
  create_table "rooms", force: :cascade do |t|
    t.string "name", null: false
  end
  create_table "messages", force: :cascade do |t|
    t.bigint "room_id", null: false
    t.bigint "creator_id"
    t.datetime "created_at"
  end
  create_table "boosts", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.bigint "booster_id"
  end
  create_table "action_text_rich_texts", force: :cascade do |t|
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.string "name", null: false
    t.text "body"
  end
  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
  end
  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "filename"
  end
end
