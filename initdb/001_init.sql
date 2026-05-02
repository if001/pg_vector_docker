\connect appdb;

-- ============================================================
-- 1. public を締める
-- ============================================================
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON DATABASE appdb FROM PUBLIC;

-- ============================================================
-- 2. app_user を作成
--    既存なら作らない
-- ============================================================
DO
$$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_roles WHERE rolname = 'app_user'
  ) THEN
    CREATE ROLE app_user
      LOGIN
      PASSWORD 'app_pw'
      NOSUPERUSER
      NOCREATEDB
      NOCREATEROLE
      NOINHERIT;
  END IF;
END
$$;

-- ============================================================
-- 3. 専用 schema を作成
--    admin が存在し、migration 実行者である前提
-- ============================================================
CREATE SCHEMA IF NOT EXISTS app AUTHORIZATION admin;
CREATE SCHEMA IF NOT EXISTS ext AUTHORIZATION admin;

ALTER ROLE admin IN DATABASE appdb SET search_path = app, ext;
GRANT USAGE ON SCHEMA app TO admin;
GRANT USAGE ON SCHEMA ext TO admin;


-- ============================================================
-- 4. pgvector は ext schema に入れる
--    CREATE EXTENSION は接続先DBで実行する
-- ============================================================
CREATE EXTENSION IF NOT EXISTS vector WITH SCHEMA ext;

-- ============================================================
-- 5. schema への権限
--    app_user は schema を使えるが、作成はできない
-- ============================================================
GRANT CONNECT ON DATABASE appdb TO app_user;

GRANT USAGE ON SCHEMA app TO app_user;
GRANT USAGE ON SCHEMA ext TO app_user;

-- public は基本使わせない方針なら付与しない
-- 必要がある場合だけ USAGE を付与する
-- GRANT USAGE ON SCHEMA public TO app_user;

-- ============================================================
-- 6. 既存オブジェクトへの権限
-- ============================================================
GRANT
  SELECT, INSERT, UPDATE, DELETE
ON ALL TABLES IN SCHEMA app
TO app_user;

GRANT
  USAGE, SELECT, UPDATE
ON ALL SEQUENCES IN SCHEMA app
TO app_user;

-- app schema に関数を置くなら必要
GRANT
  EXECUTE
ON ALL FUNCTIONS IN SCHEMA app
TO app_user;

-- ============================================================
-- 7. 今後 admin が作るオブジェクトへのデフォルト権限
--    ※ migrations を実行する role が admin でないなら
--       FOR ROLE admin をその role に変更してください
-- ============================================================
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA app
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_user;

ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA app
  GRANT USAGE, SELECT, UPDATE ON SEQUENCES TO app_user;

ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA app
  GRANT EXECUTE ON FUNCTIONS TO app_user;

-- ============================================================
-- 8. search_path
--    app を先頭にし、ext を続ける
--    public は基本入れない
-- ============================================================
ALTER ROLE app_user SET search_path = app, ext;


-- 追加のDB
CREATE DATABASE chat_agent_ts;
