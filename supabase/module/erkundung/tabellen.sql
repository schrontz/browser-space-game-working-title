-- Modul erkundung: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.erkundet (
    user_id uuid NOT NULL,
    q integer NOT NULL,
    r integer NOT NULL
);

CREATE TABLE public.erkundungen (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    q integer NOT NULL,
    r integer NOT NULL,
    kosten jsonb NOT NULL,
    punkte double precision NOT NULL,
    start double precision,
    ende double precision
);

ALTER TABLE public.erkundungen ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.erkundungen_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.erkundet
    ADD CONSTRAINT erkundet_pkey PRIMARY KEY (user_id, q, r);

ALTER TABLE ONLY public.erkundungen
    ADD CONSTRAINT erkundungen_pkey PRIMARY KEY (id);

CREATE INDEX erkundungen_user_idx ON public.erkundungen USING btree (user_id);

ALTER TABLE ONLY public.erkundet
    ADD CONSTRAINT erkundet_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.erkundungen
    ADD CONSTRAINT erkundungen_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE POLICY "Eigene Erkundungen lesen" ON public.erkundungen FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Eigene erkundete Kacheln lesen" ON public.erkundet FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

ALTER TABLE public.erkundet ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.erkundungen ENABLE ROW LEVEL SECURITY;
