# Strategia kopii – baza blog

Cel: RPO = 5 min (mogę stracić max 5 minut danych).

- **Kopia pełna** – codziennie w nocy, `pg_basebackup`.
- **Archiwizacja WAL** – każdy plik WAL kopiowany do archiwum. `archive_timeout = 60s`,
  więc plik trafia do archiwum co minutę. tracę max ok. 1 min, czyli mniej niż 5.
- **Retencja** – trzymam 7 dni (7 kopii pełnych + WAL od najstarszej).
- **Drugie miejsce** – kopie i WAL kopiowane na inny dysk (`/mnt/d`), żeby awaria
  jednego dysku nie zabrała wszystkiego.
- **Sprawdzanie** – po każdej kopii `pg_verifybackup`, a w `pg_stat_archiver`
  patrzę, czy `failed_count` nie rośnie.
- **Test odtwarzania** – raz w miesiącu odtwarzam bazę na osobnym klastrze.
