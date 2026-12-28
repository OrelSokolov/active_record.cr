# SQLite immediate transactions (Rails 8.1 sqlite3_adapter#
# begin_db_transaction → BEGIN IMMEDIATE TRANSACTION): внешний BEGIN
# берёт write-lock сразу и упирается в занятый lock мгновенно, а не
# молча проходит (deferred) и не ловит SQLITE_BUSY в первом UPDATE.
#
# Детерминированный оракул: сырое соединение держит write-lock
# (BEGIN IMMEDIATE), AR-транзакция с read-only блоком стартует с
# busy_timeout=0 — deferred BEGIN прошёл бы без ошибки.

require "spec"
require "file_utils"
require "process"
require "../src/active_record_cr"

DB_PATH = File.join(Dir.tempdir, "crails_ar_sqlite_immediate_#{Process.pid}.sqlite3")

describe "ActiveRecord SQLite immediate transactions" do
  before_all do
    FileUtils.rm_f(DB_PATH)
    FileUtils.rm_f("#{DB_PATH}-wal")
    FileUtils.rm_f("#{DB_PATH}-shm")
    # Raw URL без pragma-параметров (как DATABASE_URL в проде) —
    # Rails 8 дефолты должен применить адаптер, а не URL.
    # NB: одно-двоеточная форма — без authority: на Windows Dir.tempdir
    # это C:\Users\..., и в форме "sqlite3://" URI.parse читает "C:"
    # как host:port ("Invalid URI: bad port" — краш CI на windows runner).
    # В форме "sqlite3:path" путь живёт в path-слоте, hostname+path
    # конкатенация sqlite3-драйвера даёт тот же filename (POSIX-поведение
    # не меняется: /abs/path и так шёл в path).
    ActiveRecord::Base.establish_connection(
      "sqlite3:#{DB_PATH}?max_pool_size=1")
    ActiveRecord::Base.connection.exec(<<-SQL)
      CREATE TABLE rooms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL
      )
    SQL
  end

  after_all do
    # Windows не удаляет файл, на который есть живой хендл: закрыть пул
    # соединений до rm_f (как sqlite_oracle_spec); на POSIX
    # unlink-открытого и так работает.
    ActiveRecord::Base.connection.close
    FileUtils.rm_f(DB_PATH)
    FileUtils.rm_f("#{DB_PATH}-wal")
    FileUtils.rm_f("#{DB_PATH}-shm")
  end

  it "applies Rails 8 pragma defaults to a raw DATABASE_URL" do
    conn = ActiveRecord::Base.connection
    conn.query_one("PRAGMA journal_mode", as: String).downcase.should eq("wal")
    conn.query_one("PRAGMA synchronous", as: Int64).should eq(1_i64) # NORMAL
    # Fair busy handler активен поверх busy_timeout: PRAGMA busy_timeout
    # НЕ сбрасывается установкой кастом-хендлера (sqlite3_busy_handler
    # подменяет только xFunc, поле busyTimeout хранит старое значение),
    # так что ноль через прагму ничего не доказывает. Поведенческий
    # оракул: процесс sqlite3 CLI держит write-lock (BEGIN IMMEDIATE +
    # CPU-CTE), конкурентная запись через AR крутится в fair-хендлере —
    # счётчик FairBusy.retries растёт, запись проходит после COMMIT.
    retries_before = ActiveRecord::FairBusy.retries

    holder = Process.new("sqlite3", [DB_PATH], input: :pipe, error: STDERR)
    # busy_timeout держит процесс терпеливым, пока пробник ниже
    # мгновенно берёт и отпускает write-lock.
    holder.input << "PRAGMA busy_timeout=10000;\n"
    holder.input << "BEGIN IMMEDIATE;\n"
    holder.input << "UPDATE rooms SET name=name;\n"
    holder.input << "WITH RECURSIVE spin(x) AS (SELECT 1 UNION ALL SELECT x+1 FROM spin WHERE x<5000000) SELECT count(*) FROM spin;\n"
    holder.input << "COMMIT;\n"
    holder.input.close

    # Дождаться захвата write-lock'а держателем: сырой пробник с
    # busy_timeout=0 мгновенно ловит "database is locked".
    probe = DB.open("sqlite3:#{DB_PATH}?busy_timeout=0")
    200.times do
      begin
        probe.exec("BEGIN IMMEDIATE")
        probe.exec("ROLLBACK")
      rescue SQLite3::Exception
        break
      end
      sleep 10.milliseconds
    end
    probe.close

    conn.exec("UPDATE rooms SET name=name")
    holder.wait.success?.should be_true
    ActiveRecord::FairBusy.retries.should be > retries_before
  end

  it "begins the outermost transaction IMMEDIATE (write-lock at BEGIN)" do
    conn = ActiveRecord::Base.connection
    conn.exec("PRAGMA busy_timeout=0")
    locker = DB.open("sqlite3:#{DB_PATH}?busy_timeout=0")
    begin
      locker.exec("BEGIN IMMEDIATE") # держим write-lock
      # Deferred BEGIN без записей в блоке прошёл бы молча — IMMEDIATE
      # натыкается на занятый lock сразу (busy_timeout=0).
      expect_raises(SQLite3::Exception, /locked|busy/i) do
        ActiveRecord::Base.transaction { 1 }
      end
    ensure
      locker.exec("ROLLBACK") rescue nil
      locker.close
      conn.exec("PRAGMA busy_timeout=5000")
    end
  end

  it "commits normally when the write-lock is free" do
    ActiveRecord::Base.transaction do
      # Внутри транзакции — только через pinned-соединение (Base.__session):
      # прямой Base.connection.exec ждёт свободное соединение пула.
      ActiveRecord::Base.__session.exec("INSERT INTO rooms (name) VALUES ('watercooler')")
    end
    ActiveRecord::Base.connection.query_one("SELECT count(*) FROM rooms", as: Int64).should eq(1_i64)
  end

  it "rolls back writes on exception inside the transaction" do
    expect_raises(Exception, "boom") do
      ActiveRecord::Base.transaction do
        ActiveRecord::Base.__session.exec("INSERT INTO rooms (name) VALUES ('ghost')")
        raise Exception.new("boom")
      end
    end
    ActiveRecord::Base.connection.query_one("SELECT count(*) FROM rooms", as: Int64).should eq(1_i64)
  end
end
