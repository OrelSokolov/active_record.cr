# Fixture schema for sqlite_oracle_spec — the same db/schema.cr format the
# dumper writes (Rails schema.rb syntax); parsed line-wise by codegen_runner
# (the t.index line proves the codegen ignores non-column lines).
ActiveRecord::Schema[8.1].define(version: 0) do
  create_table "rooms", force: :cascade do |t|
    t.text "name", null: false
    t.string "kind", default: "open", null: false
    t.json "settings"
    t.string "involvement", default: "mentions"
    t.boolean "archived", default: false, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
    t.index ["name"], name: "index_rooms_on_name"
  end
  create_table "messages", force: :cascade do |t|
    t.integer "room_id", null: false
    t.text "body", null: false
    t.string "client_message_id"
    t.boolean "pinned", default: false, null: false
    t.datetime "created_at"
    t.datetime "updated_at"
  end
end
