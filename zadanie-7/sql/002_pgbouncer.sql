-- 002: funkcja dla auth_query – zwraca PgBouncerowi skrót hasła użytkownika.
CREATE SCHEMA pgbouncer;
GRANT USAGE ON SCHEMA pgbouncer TO pgbouncer_auth;

CREATE FUNCTION pgbouncer.user_lookup(p_usename text, OUT uname text, OUT phash text)
RETURNS record LANGUAGE sql SECURITY DEFINER SET search_path = pg_catalog AS $$
    SELECT usename::text, passwd::text FROM pg_shadow WHERE usename = p_usename AND NOT usesuper
$$;

REVOKE ALL ON FUNCTION pgbouncer.user_lookup(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION pgbouncer.user_lookup(text) TO pgbouncer_auth;
