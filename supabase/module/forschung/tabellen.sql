-- Modul forschung: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.forschung_typen (
    id text NOT NULL,
    name text NOT NULL,
    labor text NOT NULL,
    reihenfolge integer NOT NULL,
    baumstufe integer,
    hoechststufe integer DEFAULT 1 NOT NULL,
    voraussetzungen text[] DEFAULT '{}'::text[] NOT NULL,
    beschreibung text NOT NULL,
    wirkung_aktiv boolean DEFAULT true NOT NULL
);

CREATE TABLE public.forschungen (
    user_id uuid NOT NULL,
    forschung text NOT NULL,
    stufe integer NOT NULL
);

CREATE TABLE public.forschungsauftraege (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    forschung text NOT NULL,
    ziel_stufe integer NOT NULL,
    labor text NOT NULL,
    kosten jsonb NOT NULL,
    punkte double precision NOT NULL,
    start double precision,
    ende double precision
);

ALTER TABLE public.forschungsauftraege ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.forschungsauftraege_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.forschung_typen
    ADD CONSTRAINT forschung_typen_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.forschungen
    ADD CONSTRAINT forschungen_pkey PRIMARY KEY (user_id, forschung);

ALTER TABLE ONLY public.forschungsauftraege
    ADD CONSTRAINT forschungsauftraege_pkey PRIMARY KEY (id);

CREATE INDEX forschungsauftraege_user_idx ON public.forschungsauftraege USING btree (user_id);

ALTER TABLE ONLY public.forschung_typen
    ADD CONSTRAINT forschung_typen_labor_fkey FOREIGN KEY (labor) REFERENCES public.gebaeude_typen(id);

ALTER TABLE ONLY public.forschungen
    ADD CONSTRAINT forschungen_forschung_fkey FOREIGN KEY (forschung) REFERENCES public.forschung_typen(id);

ALTER TABLE ONLY public.forschungen
    ADD CONSTRAINT forschungen_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.forschungsauftraege
    ADD CONSTRAINT forschungsauftraege_forschung_fkey FOREIGN KEY (forschung) REFERENCES public.forschung_typen(id);

ALTER TABLE ONLY public.forschungsauftraege
    ADD CONSTRAINT forschungsauftraege_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE POLICY "Eigene Forschungen lesen" ON public.forschungen FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Eigene Forschungsaufträge lesen" ON public.forschungsauftraege FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Forschungstypen lesen" ON public.forschung_typen FOR SELECT TO authenticated USING (true);

ALTER TABLE public.forschung_typen ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.forschungen ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.forschungsauftraege ENABLE ROW LEVEL SECURITY;

GRANT SELECT ON TABLE public.forschung_typen TO authenticated;


--
-- PostgreSQL database dump complete
--
