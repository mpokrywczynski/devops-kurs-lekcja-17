# Zadanie 7 – warstwa danych sklepu (PostgreSQL)

Cel: RPO ≤ 1 min, RTO ≤ 2 min. Wszystko na jednej maszynie (WSL, Ubuntu 22.04, PostgreSQL 14).

## Uruchomienie

```bash
sudo apt install patroni etcd-server etcd-client haproxy pgbouncer
sudo systemctl disable --now etcd haproxy pgbouncer && sudo systemctl stop pgbouncer
cp .env.example .env && chmod 600 .env       # wpisz hasła
./warstwa.sh start
for f in sql/00[123]_*.sql; do psql -h 127.0.0.1 -p 5000 -U postgres -d sklep -1 -f "$f"; done
```

## Migracje

| Plik | Co robi |
|---|---|
| 001_schemat.sql | tabele `zamowienia` i `zdarzenia` (partycjonowana po dniach) |
| 002_pgbouncer.sql | funkcja dla `auth_query` |
| 003_partycje.sql | funkcja `utrzymaj_partycje()` – tworzy partycje na 3 dni do przodu, usuwa starsze niż 7 dni (cron codziennie 00:05) |
| 004_expand.sql | EXPAND: nowa kolumna `kwota_brutto` + wyzwalacz kopiujący `kwota` |
| 005_contract.sql | CONTRACT: usunięcie starej kolumny `kwota` |

Expand–contract zrobiony przy działającej aplikacji: stara i nowa wersja pisały naraz,
potem stara wyłączona, potem contract. **0 błędów** w logu aplikacji.

## Runbook – awaria lidera

1. `./warstwa.sh status` – kto jest liderem, czy jest `Sync Standby`.
2. Nic nie rób przez ~40 s – Patroni sam przełączy na replikę synchroniczną.
3. `./warstwa.sh status` – nowy lider, TL o 1 większy.
4. Sprawdź zapis: `psql -h 127.0.0.1 -p 6432 -U sklep_app -d sklep -c "SELECT inet_server_port(), pg_is_in_recovery()"` → port nowego lidera, `f`.
5. Gdy padnięty węzeł wróci – uruchom jego Patroni (te same zmienne co w `warstwa.sh`).
   Patroni sam zrobi `pg_rewind` i dołączy go jako replikę.

Awaria jednego etcd – nic nie robić, 2 z 3 to kworum. Uruchomić go ponownie linią `etcd …` z `warstwa.sh`.

## PITR – odtworzenie do punktu w czasie

Kopia pełna: `pg_basebackup -h 127.0.0.1 -p 5000 -U replikator -D /srv/lab17/kopie/baza-1 -Fp -Xs -c fast`
+ `pg_verifybackup`. Odtworzenie – jak w zadaniu 4:

```bash
cp -a /srv/lab17/kopie/baza-1 /srv/lab17/odtworzona
cat >> /srv/lab17/odtworzona/postgresql.auto.conf <<'EOF'
port = 5450
archive_mode = 'off'
synchronous_standby_names = ''
restore_command = 'cp /srv/lab17/archiwum/%f %p'
recovery_target_time = 'CZAS-Z-PG_WALDUMP'
recovery_target_inclusive = 'off'
recovery_target_action = 'promote'
EOF
touch /srv/lab17/odtworzona/recovery.signal
/usr/lib/postgresql/14/bin/pg_ctl -D /srv/lab17/odtworzona -l /srv/lab17/logi/odtworzona.log start
```

Czas COMMIT błędnej transakcji: `pg_waldump -x <xid> /srv/lab17/archiwum/0*`.
`synchronous_standby_names = ''` – kopia z Patroni ma wpisaną replikę synchroniczną,
bez tego COMMIT w odtworzonej bazie czekałby w nieskończoność.

## Ćwiczenie awaryjne – wyniki (30.11.2026)

| Scenariusz | Przewidywanie | Wynik |
|---|---|---|
| kill -9 lidera n3 | przerwa ~30–40 s, lider n1, nic nie ginie | przerwa **30,5 s** (16:05:42 → 16:06:12), lider n1, TL 1→2, **0 utraconych** |
| powrót n3 | wraca jako replika | `pg_rewind: Done!`, n3 = Replica na TL 2 |
| kill etcd-e1 | nic się nie dzieje | lider bez zmian, **brak przerwy** w zapisach |

Uwagi:
- aplikacja nie dostała ani jednego błędu – PgBouncer trzymał ją w kolejce, aż był nowy lider.
  Przerwę widać jako lukę w czasach w logu aplikacji.
- 0 utraconych: każde `id` z `OK` w logu aplikacji jest w bazie (porównanie `comm`).
- po przełączeniu `id` przeskoczyło o ~30 – sekwencja zapisuje się w WAL z zapasem 32, to normalne.

## Znane ograniczenia

- wszystko na jednym komputerze – jego awaria zabiera całość,
- HAProxy i PgBouncer są pojedyncze – na produkcji po dwa + wirtualny IP (keepalived),
- hasło `pgbouncer_auth` jest w `/srv/lab17/userlist.txt` (prawa 600, poza repo),
- archiwum WAL na tym samym dysku co baza,
- `warstwa.sh start` uruchamia wszystko od zera – nie odpalać drugi raz na działającym klastrze.
