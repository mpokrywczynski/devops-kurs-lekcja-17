#!/usr/bin/env bash
# Warstwa danych sklepu (lekcja 17, zad. 7): etcd ×3 → Patroni ×3 → HAProxy → PgBouncer
# Użycie: ./warstwa.sh start | stop | status
set -euo pipefail
cd "$(dirname "$0")"

LAB=/srv/lab17          # dane, logi, pliki pid – poza repozytorium
ETCD=127.0.0.1:23791,127.0.0.1:23792,127.0.0.1:23793

set -a; source .env; set +a     # hasła tylko w .env (poza Gitem); Patroni czyta je ze zmiennych PATRONI_*
export PGPASSWORD=$PATRONI_SUPERUSER_PASSWORD     # dla psql w kroku 4

start() {
    [ -d $LAB ] || sudo install -d -o "$USER" $LAB
    mkdir -p $LAB/{etcd,dane,archiwum,kopie,logi,run}

    # 1. etcd – 3 węzły (DCS)
    for i in 1 2 3; do
        nohup etcd --name e$i --data-dir $LAB/etcd/e$i \
            --listen-client-urls http://127.0.0.1:2379$i --advertise-client-urls http://127.0.0.1:2379$i \
            --listen-peer-urls http://127.0.0.1:2380$i --initial-advertise-peer-urls http://127.0.0.1:2380$i \
            --initial-cluster e1=http://127.0.0.1:23801,e2=http://127.0.0.1:23802,e3=http://127.0.0.1:23803 \
            >> $LAB/logi/etcd-e$i.log 2>&1 &
        echo $! > $LAB/run/etcd-e$i.pid
    done
    sleep 3

    # 2. Patroni – 3 węzły; n1 = PostgreSQL 5441 + API 8008, n2 = 5442 + 8009, n3 = 5443 + 8010
    for i in 1 2 3; do
        PATRONI_NAME=n$i \
        PATRONI_RESTAPI_LISTEN=127.0.0.1:$((8007 + i)) PATRONI_RESTAPI_CONNECT_ADDRESS=127.0.0.1:$((8007 + i)) \
        PATRONI_POSTGRESQL_LISTEN=127.0.0.1:544$i PATRONI_POSTGRESQL_CONNECT_ADDRESS=127.0.0.1:544$i \
        PATRONI_POSTGRESQL_DATA_DIR=$LAB/dane/n$i PATRONI_POSTGRESQL_PGPASS=$LAB/run/pgpass-n$i \
            nohup patroni konfiguracja/patroni.yml >> $LAB/logi/patroni-n$i.log 2>&1 &
        echo $! > $LAB/run/patroni-n$i.pid
    done

    # 3. HAProxy – zapis :5000, odczyt :5001
    haproxy -f konfiguracja/haproxy.cfg -D -p $LAB/run/haproxy.pid

    # 4. poczekaj na lidera, załóż role i bazę (tylko za pierwszym razem)
    until psql -h 127.0.0.1 -p 5000 -U postgres -d postgres -Xc "SELECT 1" > /dev/null 2>&1; do sleep 2; done
    psql -h 127.0.0.1 -p 5000 -U postgres -d postgres -Xq -v app="$APP_PASSWORD" -v bouncer="$PGBOUNCER_AUTH_PASSWORD" <<'SQL'
SELECT format('CREATE ROLE sklep_app LOGIN PASSWORD %L', :'app')
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'sklep_app') \gexec
SELECT format('CREATE ROLE pgbouncer_auth LOGIN PASSWORD %L', :'bouncer')
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'pgbouncer_auth') \gexec
SELECT 'CREATE DATABASE sklep' WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'sklep') \gexec
SQL

    # 5. PgBouncer :6432 – hasło konta pgbouncer_auth tylko w userlist.txt (prawa 600, poza repo)
    ( umask 077; echo "\"pgbouncer_auth\" \"$PGBOUNCER_AUTH_PASSWORD\"" > $LAB/userlist.txt )
    pgbouncer -d konfiguracja/pgbouncer.ini

    status
}

stop() {
    kill "$(cat $LAB/run/pgbouncer.pid)" "$(cat $LAB/run/haproxy.pid)" 2> /dev/null || true
    for i in 1 2 3; do kill "$(cat $LAB/run/patroni-n$i.pid)" 2> /dev/null || true; done
    sleep 10        # Patroni zatrzymuje PostgreSQL – etcd gasimy na końcu
    for i in 1 2 3; do kill "$(cat $LAB/run/etcd-e$i.pid)" 2> /dev/null || true; done
}

status() {
    patronictl -c konfiguracja/patroni.yml list
    ETCDCTL_API=3 etcdctl --endpoints=$ETCD endpoint health
}

case "${1:-}" in
    start)  start ;;
    stop)   stop ;;
    status) status ;;
    *)      echo "Użycie: $0 start | stop | status"; exit 1 ;;
esac
