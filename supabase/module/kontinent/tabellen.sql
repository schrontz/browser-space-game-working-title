-- Modul kontinent: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.expeditionen (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    trupp_id bigint,
    x integer NOT NULL,
    y integer NOT NULL,
    start double precision NOT NULL,
    ende double precision NOT NULL,
    ergebnis text NOT NULL,
    kosten jsonb NOT NULL,
    abgeschlossen boolean DEFAULT false NOT NULL,
    bericht text,
    entscheidung text,
    nr integer DEFAULT 0 NOT NULL,
    CONSTRAINT expeditionen_entscheidung_check CHECK ((entscheidung = ANY (ARRAY['untersuchen'::text, 'weiterziehen'::text]))),
    CONSTRAINT expeditionen_ergebnis_check CHECK ((ergebnis = ANY (ARRAY['gut'::text, 'spaet'::text, 'verloren'::text])))
);

ALTER TABLE public.expeditionen ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.expeditionen_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.hoehlen (
    user_id uuid NOT NULL,
    nr integer DEFAULT 0 NOT NULL,
    x integer NOT NULL,
    y integer NOT NULL,
    menge double precision NOT NULL
);

CREATE TABLE public.kontinent_erkundet (
    user_id uuid NOT NULL,
    x integer NOT NULL,
    y integer NOT NULL,
    nr integer DEFAULT 0 NOT NULL
);

CREATE TABLE public.trupps (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    fertig double precision NOT NULL,
    kosten jsonb NOT NULL,
    nr integer DEFAULT 0 NOT NULL,
    flug_start double precision,
    flug_ende double precision
);

ALTER TABLE public.trupps ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.trupps_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.expeditionen
    ADD CONSTRAINT expeditionen_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.hoehlen
    ADD CONSTRAINT hoehlen_pkey PRIMARY KEY (user_id, nr, x, y);

ALTER TABLE ONLY public.kontinent_erkundet
    ADD CONSTRAINT kontinent_erkundet_pkey PRIMARY KEY (user_id, nr, x, y);

ALTER TABLE ONLY public.trupps
    ADD CONSTRAINT trupps_pkey PRIMARY KEY (id);

CREATE INDEX expeditionen_user_id_idx ON public.expeditionen USING btree (user_id);

CREATE INDEX trupps_user_id_idx ON public.trupps USING btree (user_id);

ALTER TABLE ONLY public.expeditionen
    ADD CONSTRAINT expeditionen_trupp_id_fkey FOREIGN KEY (trupp_id) REFERENCES public.trupps(id) ON DELETE SET NULL;

ALTER TABLE ONLY public.expeditionen
    ADD CONSTRAINT expeditionen_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.hoehlen
    ADD CONSTRAINT hoehlen_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.kontinent_erkundet
    ADD CONSTRAINT kontinent_erkundet_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.trupps
    ADD CONSTRAINT trupps_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE POLICY "Eigene erkundete Kontinentfelder lesen" ON public.kontinent_erkundet FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

ALTER TABLE public.expeditionen ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.hoehlen ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.kontinent_erkundet ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.trupps ENABLE ROW LEVEL SECURITY;
