# {{ run }} helper: prints ActiveRecord model code for one table.
# Invoked from base.cr as `run("#{__DIR__}/codegen_runner.cr", class_name)`.
# Reads db/schema.cr (or CRAILS_SCHEMA) — dumped by `ar_schema_dump` /
# `crails db:migrate`: the Rails schema.rb-syntax DSL, the single source
# of truth (`crails db:schema:load` round-trips the very same file).
#
# The DSL text is parsed line-wise — safe because the dumper emits a rigid
# one-column-per-line format with a fixed option order (limit, precision,
# scale, default, null; see SchemaDumper.column_line). Hand-written
# schema.cr files must follow the same layout.
#
# Attribute generation is delegated to the `ar_codegen` macro in base.cr
# (string column names keep PostgreSQL keywords like `until` working).

# Underscore + pluralize (mirror of ActiveSupport::Inflector; this runner
# is a standalone program and cannot call runtime code).
def underscore(camel : String) : String
  camel.gsub(/::/, "/")
    .gsub(/([A-Z]+)([A-Z][a-z])/, "\\1_\\2")
    .gsub(/([a-z\d])([A-Z])/, "\\1_\\2")
    .tr("-", "_")
    .downcase
end

PLURAL_RULES = {
  /(s)tudy$/              => "\\1tudies",
  /(matr)ix$/             => "\\1ices",
  /(vert|ind)ex$/         => "\\1ices",
  /(x|ch|ss|sh)$/         => "\\1es",
  /([^aeiouy]|qu)y$/      => "\\1ies",
  /(?:([^f])fe|([lr])f)$/ => "\\1\\2ves",
  /(hive)$/               => "\\1s",
  /([^o])o$/              => "\\1oes",
  /(.*)$/                 => "\\1s",
}

UNCOUNTABLES = %w(equipment information rice money species series fish sheep jeans police)
IRREGULARS = {
  "person" => "people",
  "man"    => "men",
  "child"  => "children",
  "sex"    => "sexes",
  "move"   => "moves",
}

def pluralize(word : String) : String
  lower = word.downcase
  return word if UNCOUNTABLES.includes?(lower)
  if irregular = IRREGULARS[lower]?
    return irregular
  end
  PLURAL_RULES.each do |rule, replacement|
    next unless word.match(rule)
    return word.sub(rule, replacement)
  end
  word + "s"
end

CLASS_NAME = ARGV[0]? || abort "codegen_runner: class name argument required"
TABLE = (ARGV[1]? && !ARGV[1].empty?) ? ARGV[1] : pluralize(underscore(CLASS_NAME))
PRIMARY_KEY = (ARGV[2]? && !ARGV[2].empty?) ? ARGV[2] : "id"
# Display name for Model.inspect: the real class name (differs from
# CLASS_NAME for STI subclasses sharing a superclass's table).
DISPLAY_NAME = (ARGV[3]? && !ARGV[3].empty?) ? ARGV[3] : CLASS_NAME
SCHEMA_PATH = ENV["CRAILS_SCHEMA"]? || "db/schema.cr"

# DSL type (SchemaDumper.dsl_type vocabulary) → Crystal ivar type.
# Reverse of dsl_type; float4/float8 collapse into `float` — both are
# Float64, nothing is lost.
def crystal_type(dsl : String) : String
  case dsl
  when "integer", "bigint" then "Int64"
  when "float"             then "Float64"
  when "decimal"           then "PG::Numeric"
  when "boolean"           then "Bool"
  when "date", "datetime"  then "Time"
  when "json", "jsonb"     then "JSON::Any"
  when "binary"            then "Bytes"
  else "String" # string, text, uuid, time, unknown
  end
end

# Display type for Model.inspect: Rails renders schema types, not the
# adapter's native names (bigint → integer, varchar → string, ...).
def rails_type(dsl : String) : String
  case dsl
  when "integer", "bigint" then "integer"
  when "float"             then "float"
  when "decimal"           then "decimal"
  when "boolean"           then "boolean"
  when "date"              then "date"
  when "datetime"          then "datetime"
  when "json", "jsonb"     then "json"
  when "binary"            then "binary"
  else "string"
  end
end

# Trailing column options → {nullable, default literal}. The dumper emits
# a fixed key order (limit/precision/scale, then default, then null), so
# the leading numeric options are stripped first and the default literal —
# which may itself contain commas — is whatever is left. Caveat: a string
# default that literally ends with ", null: false" cannot round-trip
# (the dumper would quote it, but hand-written files must avoid it).
def parse_options(rest : String?) : {Bool, String?}
  return {true, nil} unless rest
  nullable = true
  # the options part starts after ", " — a lone "null: false" has no
  # leading comma (e.g. t.string "title", null: false)
  if rest.ends_with?(", null: false") || rest == "null: false"
    nullable = false
    rest = rest.ends_with?(", null: false") ? rest[0, rest.size - ", null: false".size] : ""
  end
  while m = rest.match(/\A(?:limit|precision|scale): \d+, /)
    rest = rest[m[0].size..]
  end
  if rest.starts_with?("default: ")
    {nullable, rest["default: ".size..]}
  else
    {nullable, nil}
  end
end

# DSL default literal → Crystal ivar default (nil when unparsable). Keeps
# `changed?` honest for new records: Post.new(views: 1).changes →
# {"views"=>[0, 1]}. Rails DSL literal forms (SchemaDumper.default_literal),
# not the adapter's `nextval('...')`-ish raw defaults.
def default_literal(dsl : String, lit : String?) : String
  return "nil" if lit.nil? || lit.empty?
  case dsl
  when "integer", "bigint"
    lit.match(/\A-?\d+\z/) ? "#{lit}_i64" : "nil"
  when "float"
    lit.match(/\A-?\d+(\.\d+)?\z/) ? lit : "nil"
  when "boolean"
    lit == "true" || lit == "false" ? lit : "nil"
  when "json", "jsonb"
    case lit
    when "[] of Int64", %(JSON.parse("[]")), %(::JSON.parse("[]")) then %(JSON.parse("[]"))
    when "{}", %(JSON.parse("{}")), %(::JSON.parse("{}"))          then %(JSON.parse("{}"))
    else "nil"
    end
  when "date", "datetime", "time"
    "nil" # expression defaults (now(), CURRENT_TIMESTAMP) are never dumped
  else # string, text, uuid: the DSL literal is already a Crystal literal
    (lit.starts_with?('"') && lit.ends_with?('"') && lit.size >= 2) ? lit : "nil"
  end
end

code = [] of String

code << "def self.table_name : String"
code << "  #{TABLE.inspect}"
code << "end"

code << "def self.primary_key : String"
code << "  #{PRIMARY_KEY.inspect}"
code << "end"

# Crystal keywords that cannot be used as named-argument parameter names
# (getter/setter still work — see ar_codegen).
RESERVED_PARAMS = %w(
  abstract alias begin break case class def do else elsif end enum ensure
  extend false for fun if in is_a? lib macro module next nil of out
  pointerof private protected require rescue respond_to? return select
  self sizeof struct super then true type typeof union until when while
  with yield
)

cols = [] of {name: String, type: String, bool: Bool, kw_ok: Bool, default: String}
raw_types = [] of String

if File.exists?(SCHEMA_PATH)
  found = false
  in_table = false
  File.each_line(SCHEMA_PATH) do |line|
    if m = line.match(/^\s*create_table "((?:[^"\\]|\\.)*)"(?:, id: false|, primary_key: "[^"]+")?, force: :cascade do \|t\|/)
      in_table = (m[1] == TABLE)
      found = true if in_table
      next
    end
    next unless in_table
    if line =~ /^\s*end\s*$/ # create_table block end
      in_table = false
      next
    end
    m = line.match(/^\s*t\.(\w+) "((?:[^"\\]|\\.)*)"(?:, (.*))?$/)
    next unless m
    dsl, name, rest = m[1], m[2], m[3]?
    next if dsl == "index" || dsl == "check_constraint" # not attribute columns
    next if name == PRIMARY_KEY # id: false tables list their pk explicitly
    nullable, default = parse_options(rest)
    cols << {
      name:    name,
      type:    crystal_type(dsl),
      bool:    dsl == "boolean",
      kw_ok:   !RESERVED_PARAMS.includes?(name),
      default: default_literal(dsl, default),
    }
    raw_types << rails_type(dsl)
  end
  abort "codegen_runner: table #{TABLE} not found in #{SCHEMA_PATH}" unless found
end

names = [PRIMARY_KEY] + cols.map(&.[:name])
code << "def self.__column_names : Array(String)"
code << "  #{names.inspect}"
code << "end"

code << "def self.__has_type_column? : Bool"
code << "  #{cols.any? { |c| c[:name] == "type"}.inspect}"
code << "end"

# Model class inspect (Rails format): Article(id: integer, title: string, ...)
inspect_parts = ["#{PRIMARY_KEY}: integer"] + cols.map_with_index { |c, i| "#{c[:name]}: #{raw_types[i]}" }
code << "def self.inspect : String"
code << "  " + "#{DISPLAY_NAME}(#{inspect_parts.join(", ")})".inspect
code << "end"

if cols.empty?
  code << "ar_codegen(#{PRIMARY_KEY.inspect}, [] of {String, String, Bool, Bool, String})"
else
  code << "ar_codegen(#{PRIMARY_KEY.inspect}, #{cols.map { |c| %([#{c[:name].inspect}, #{c[:type].inspect}, #{c[:bool]}, #{c[:kw_ok]}, #{c[:default]}]) }.join(", ").insert(0, "[").insert(-1, "]")})"
end

code << "def to_param : String"
code << "  id.to_s"
code << "end"

code << "def inspect : String"
code << %(  parts = attributes.map { |k, v| "\#{k}: \#{v.inspect}" })
code << %(  "#<\#{self.class.name || "?"} \#{parts.join(", ")}>")
code << "end"

code << "def to_s : String"
code << "  inspect"
code << "end"

code << "def reload! : self"
code << "  fresh = self.class.find?(id.not_nil!)"
code << %(  raise ActiveRecord::RecordNotFound.new("record \#{id} gone") unless fresh)
code << %(  assign_attributes(fresh.attributes.reject { |k, _| k == "id" }))
code << "  @id = fresh.id"
code << "  self"
code << "end"

puts code.join("\n")
