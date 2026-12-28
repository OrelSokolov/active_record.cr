# ar_schema_load: the `crails db:schema:load` analog — executes db/schema.cr
# (or CRAILS_SCHEMA) through the migration DSL into the connected database
# (Schema[8.1].define → create_table statements + assume_migrated_upto).
# CI uses it to build the read-only datalake fixture (data_lake_development)
# from the tracked db/schema.cr; in an app it works the same way from the
# app root (lib/active_record_cr is the real shard checkout there).
#
#   DATABASE_URL=postgres://... bin/ar_schema_load
#
# The schema file requires the shard by name (as in a real app, where it
# lives in lib/); a shard cannot require itself, so a tiny runner is
# compiled from the repo/app root with a self-symlink in lib/ emulating the
# app layout — the same mechanism as the round-trip in spec/schema_spec.cr.

require "../src/active_record_cr"

url = ARGV[0]? || ENV["DATABASE_URL"]? || abort "usage: ar_schema_load [DATABASE_URL]"
schema = ENV["CRAILS_SCHEMA"]? || "db/schema.cr"
abort "schema file #{schema} not found" unless File.exists?(schema)

Dir.mkdir_p("tmp")
File.write("tmp/schema_to_load.cr", File.read(schema))
File.write("tmp/schema_load_runner.cr", <<-CODE)
  require "active_record_cr"

  ActiveRecord::Base.establish_connection(#{url.inspect})

  require "./schema_to_load"

  tables = ActiveRecord::Base.connection.query_one(
    %(SELECT count(*) FROM pg_tables WHERE schemaname = 'public'), as: Int64)
  puts "loaded \#{tables} tables from \#{#{schema.inspect}}"
CODE
Dir.mkdir_p("lib")
File.symlink("..", "lib/active_record_cr") unless File.symlink?("lib/active_record_cr") || File.exists?("lib/active_record_cr")

status = Process.run("crystal", ["run", "tmp/schema_load_runner.cr"],
  output: :inherit, error: :inherit)
exit(status.exit_code) unless status.success?
