-- Modul welt: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.orte (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    seed text DEFAULT (gen_random_uuid())::text NOT NULL,
    generator_version integer DEFAULT 2 NOT NULL
);

ALTER TABLE public.orte ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.orte_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.vorkommen (
    user_id uuid NOT NULL,
    q integer NOT NULL,
    r integer NOT NULL,
    rohstoff text NOT NULL
);

ALTER TABLE ONLY public.orte
    ADD CONSTRAINT orte_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.orte
    ADD CONSTRAINT orte_user_id_key UNIQUE (user_id);

ALTER TABLE ONLY public.vorkommen
    ADD CONSTRAINT vorkommen_pkey PRIMARY KEY (user_id, q, r);

ALTER TABLE ONLY public.orte
    ADD CONSTRAINT orte_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.vorkommen
    ADD CONSTRAINT vorkommen_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE POLICY "Eigene Vorkommen lesen" ON public.vorkommen FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

ALTER TABLE public.orte ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.vorkommen ENABLE ROW LEVEL SECURITY;
