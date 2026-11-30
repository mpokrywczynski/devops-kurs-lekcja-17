-- 004 EXPAND: nowa kolumna kwota_brutto obok starej kwota.
-- Wyzwalacz pilnuje, żeby obie kolumny były równe – działa stara i nowa wersja aplikacji naraz.
SET lock_timeout = '3s';    -- tabela zajęta → przerwij, zamiast blokować wszystkich za sobą

ALTER TABLE zamowienia ADD COLUMN kwota_brutto numeric(10,2);     -- bez DEFAULT = natychmiast

CREATE FUNCTION kopiuj_kwote() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.kwota_brutto := coalesce(NEW.kwota_brutto, NEW.kwota);   -- stara aplikacja podała kwota
    NEW.kwota        := coalesce(NEW.kwota, NEW.kwota_brutto);   -- nowa aplikacja podała kwota_brutto
    RETURN NEW;
END $$;

CREATE TRIGGER kopiuj_kwote BEFORE INSERT ON zamowienia
    FOR EACH ROW EXECUTE FUNCTION kopiuj_kwote();

UPDATE zamowienia SET kwota_brutto = kwota WHERE kwota_brutto IS NULL;   -- stare wiersze
