-- 001: tabele sklepu
CREATE TABLE zamowienia (
    id        bigint        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    klient    text          NOT NULL,
    kwota     numeric(10,2) NOT NULL,
    utworzono timestamptz   NOT NULL DEFAULT now()
);

CREATE TABLE zdarzenia (
    id        bigint      GENERATED ALWAYS AS IDENTITY,
    typ       text        NOT NULL,
    utworzono timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (id, utworzono)
) PARTITION BY RANGE (utworzono);

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO sklep_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO sklep_app;
