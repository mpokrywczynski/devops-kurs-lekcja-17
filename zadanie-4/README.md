# Zadanie 4 – odtworzenie bazy do punktu w czasie (PITR)

Baza: kopia bloga z lekcji 16.
Strategia: [strategia.md](strategia.md)

## Zrobione

1. Włączyłem archiwizację WAL (`archive_mode = on`, `archive_timeout = 60s`).
2. Skopiowałem bloga do klastra `pitr` (`pg_dump | pg_restore`).
3. Zrobiłem kopię pełną `pg_basebackup` i sprawdziłem ją `pg_verifybackup`.
4. Po kopii dodałem tag `po-kopii` – ma wrócić z WAL.
5. „Awaria”: `DELETE FROM artykuly WHERE id <= 50`, potem tag `po-awarii`.
6. Odtworzyłem kopię do nowego klastra `14/odtworzona` do chwili sprzed DELETE.

## Znacznik czasu

**2026-11-30 14:53:10.958534 CET**

Skąd: z WAL. `pg_waldump -x 797` pokazał rekord COMMIT transakcji z DELETE:

```
rmgr: Transaction ... tx: 797, lsn: 0/05013800, ... desc: COMMIT 2026-11-30 14:53:10.958534 CET
```

Ustawiłem `recovery_target_inclusive = off`, więc odtwarzanie zatrzymało się tuż **przed** tym COMMIT.

## Log odtwarzania

```
14:54:47.285 LOG:  starting point-in-time recovery to 2026-11-30 14:53:10.958534+01
14:54:47.394 LOG:  recovery stopping before commit of transaction 797, time 2026-11-30 14:53:10.958534+01
14:54:47.509 LOG:  archive recovery complete
```

## Wynik

| | artykuły | komentarze | artykuly_tagi | po-kopii (z WAL) | po-awarii |
|---|---|---|---|---|---|
| uszkodzona | 50 | 225 | 123 | 1 | 1 |
| odtworzona | 100 | 500 | 247 | 1 | 0 |

- usunięte artykuły wróciły razem z komentarzami i tagami,
- zmiana zrobiona po kopii pełnej wróciła z archiwum WAL,
- zapis po awarii przepadł – tak ma być, cofnąłem się do chwili sprzed błędu.

## RPO

`archive_timeout = 60s` → WAL trafia do archiwum co najmniej raz na minutę,
więc tracę maksymalnie ok. 1 minutę danych. Wymagane było 5 minut – spełnione.
