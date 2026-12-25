-- Modul siedlungen: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.kapseln (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    fertig double precision NOT NULL,
    kosten jsonb NOT NULL,
    x integer,
    y integer,
    start double precision,
    ende double precision,
    nr integer DEFAULT 0 NOT NULL
);

ALTER TABLE public.kapseln ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.kapseln_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.siedlungen (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    user_id uuid NOT NULL,
    x integer NOT NULL,
    y integer NOT NULL,
    name text NOT NULL,
    nr integer DEFAULT 0 NOT NULL
);

CREATE TABLE public.spieler_wahl (
    user_id uuid NOT NULL,
    ort uuid NOT NULL
);

ALTER TABLE ONLY public.kapseln
    ADD CONSTRAINT kapseln_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.siedlungen
    ADD CONSTRAINT siedlungen_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.siedlungen
    ADD CONSTRAINT siedlungen_user_id_nr_x_y_key UNIQUE (user_id, nr, x, y);

ALTER TABLE ONLY public.spieler_wahl
    ADD CONSTRAINT spieler_wahl_pkey PRIMARY KEY (user_id);

CREATE INDEX kapseln_user_id_idx ON public.kapseln USING btree (user_id);

ALTER TABLE ONLY public.kapseln
    ADD CONSTRAINT kapseln_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.siedlungen
    ADD CONSTRAINT siedlungen_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.spieler_wahl
    ADD CONSTRAINT spieler_wahl_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE public.kapseln ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.siedlungen ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.spieler_wahl ENABLE ROW LEVEL SECURITY;
