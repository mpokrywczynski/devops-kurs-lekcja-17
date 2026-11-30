-- 005 CONTRACT: dopiero gdy żadna wersja aplikacji nie używa kolumny kwota.
SET lock_timeout = '3s';
DROP TRIGGER kopiuj_kwote ON zamowienia;
DROP FUNCTION kopiuj_kwote();
ALTER TABLE zamowienia ALTER COLUMN kwota_brutto SET NOT NULL;
ALTER TABLE zamowienia DROP COLUMN kwota;
