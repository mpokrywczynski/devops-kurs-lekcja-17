-- 003: partycje tabeli zdarzenia – tworzy na dziś + 3 dni, usuwa starsze niż 7 dni.
CREATE FUNCTION utrzymaj_partycje() RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    d date;
    r record;
BEGIN
    FOR d IN SELECT generate_series(current_date, current_date + 3, interval '1 day')::date LOOP
        EXECUTE format('CREATE TABLE IF NOT EXISTS %I PARTITION OF zdarzenia FOR VALUES FROM (%L) TO (%L)',
                       'zdarzenia_' || to_char(d, 'YYYYMMDD'), d, d + 1);
    END LOOP;

    FOR r IN SELECT c.relname FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid
              WHERE i.inhparent = 'zdarzenia'::regclass
                AND to_date(right(c.relname, 8), 'YYYYMMDD') < current_date - 7
    LOOP
        RAISE NOTICE 'usuwam %', r.relname;
        EXECUTE format('DROP TABLE %I', r.relname);
    END LOOP;
END $$;

SELECT utrzymaj_partycje();
