#!/usr/bin/env bash
KOLUMNA=${KOLUMNA:-kwota}
while true; do
    if id=$(psql -h 127.0.0.1 -p 6432 -U sklep_app -d sklep -XAtq -c "
            INSERT INTO zdarzenia (typ) VALUES ('nowe zamówienie');
            INSERT INTO zamowienia (klient, $KOLUMNA) VALUES ('test', 10) RETURNING id" 2> /dev/null); then
        echo "$(date +%T.%3N) OK $id"
    else
        echo "$(date +%T.%3N) BLAD"
    fi
    sleep 0.2
done | tee -a /srv/lab17/logi/aplikacja.log
