# Fixture schema for callbacks_enum_spec — the db/schema.cr format (Rails
# schema.rb syntax) the dumper writes; parsed line-wise by codegen_runner.
ActiveRecord::Schema[8.1].define(version: 0) do
  create_table "gadgets", force: :cascade do |t|
    t.string "name"
    t.bigint "status"
    t.bigint "kind"
    t.bigint "widgets_count", default: 0
    t.datetime "created_at"
    t.datetime "updated_at"
  end
end
