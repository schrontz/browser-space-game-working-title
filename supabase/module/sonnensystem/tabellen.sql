-- Modul sonnensystem: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Ein Sonnensystem gehört keinem Spieler fest: Heute hat jeder sein eigenes, später können sich mehrere eins teilen.
-- Sonne, Bahnen und Planeten stehen nicht hier, sie werden aus dem Seed berechnet.
CREATE TABLE public.sonnensysteme (
    id bigint NOT NULL,
    seed text NOT NULL,
    generator_version integer DEFAULT 1 NOT NULL
);

ALTER TABLE public.sonnensysteme ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.sonnensysteme_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

-- In welchem Sonnensystem der Heimatplanet eines Spielers liegt
CREATE TABLE public.system_spieler (
    user_id uuid NOT NULL,
    system_id bigint NOT NULL
);

ALTER TABLE ONLY public.sonnensysteme
    ADD CONSTRAINT sonnensysteme_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.system_spieler
    ADD CONSTRAINT system_spieler_pkey PRIMARY KEY (user_id);

ALTER TABLE ONLY public.system_spieler
    ADD CONSTRAINT system_spieler_system_id_fkey FOREIGN KEY (system_id) REFERENCES public.sonnensysteme(id);

ALTER TABLE ONLY public.system_spieler
    ADD CONSTRAINT system_spieler_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE INDEX system_spieler_system_id_idx ON public.system_spieler USING btree (system_id);

ALTER TABLE public.sonnensysteme ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.system_spieler ENABLE ROW LEVEL SECURITY;
