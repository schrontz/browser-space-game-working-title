-- Modul gebaeude: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.bauauftraege (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    gebaeude_id bigint NOT NULL,
    ziel_stufe integer NOT NULL,
    kosten jsonb NOT NULL,
    bau_start double precision,
    bau_ende double precision
);

ALTER TABLE public.bauauftraege ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.bauauftraege_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.gebaeude (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    typ text NOT NULL,
    q integer NOT NULL,
    r integer NOT NULL,
    stufe integer DEFAULT 0 NOT NULL,
    prioritaet smallint DEFAULT 2 NOT NULL,
    leistung smallint DEFAULT 100 NOT NULL,
    CONSTRAINT gebaeude_leistung_check CHECK ((leistung = ANY (ARRAY[0, 25, 50, 75, 100]))),
    CONSTRAINT gebaeude_prioritaet_check CHECK (((prioritaet >= 1) AND (prioritaet <= 3)))
);

ALTER TABLE public.gebaeude ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.gebaeude_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.gebaeude_typen (
    id text NOT NULL,
    name text NOT NULL,
    reihenfolge integer NOT NULL,
    baubar boolean DEFAULT true NOT NULL,
    kosten jsonb DEFAULT '{}'::jsonb NOT NULL,
    erzeugt jsonb DEFAULT '{}'::jsonb NOT NULL,
    verbraucht jsonb DEFAULT '{}'::jsonb NOT NULL,
    energie double precision DEFAULT 0 NOT NULL,
    arbeiter double precision DEFAULT 0 NOT NULL,
    bewohner double precision DEFAULT 0 NOT NULL,
    lagerplatz double precision DEFAULT 0 NOT NULL,
    hoechststufe integer DEFAULT 20 NOT NULL,
    kosten_ab_stufe integer DEFAULT 1 NOT NULL,
    gasplatz double precision DEFAULT 0 NOT NULL,
    freischaltung jsonb,
    braucht_vorkommen text,
    zusatzkosten jsonb,
    zusatz_ab_stufe integer DEFAULT 4 NOT NULL,
    forschung text,
    einmalig boolean DEFAULT false NOT NULL,
    umwelt double precision DEFAULT 0 NOT NULL
);

ALTER TABLE ONLY public.bauauftraege
    ADD CONSTRAINT bauauftraege_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.gebaeude
    ADD CONSTRAINT gebaeude_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.gebaeude_typen
    ADD CONSTRAINT gebaeude_typen_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.gebaeude
    ADD CONSTRAINT gebaeude_user_id_q_r_key UNIQUE (user_id, q, r);

CREATE INDEX bauauftraege_gebaeude_idx ON public.bauauftraege USING btree (gebaeude_id);

CREATE INDEX bauauftraege_user_idx ON public.bauauftraege USING btree (user_id);

CREATE INDEX gebaeude_typ_idx ON public.gebaeude USING btree (typ);

CREATE INDEX gebaeude_user_idx ON public.gebaeude USING btree (user_id);

ALTER TABLE ONLY public.bauauftraege
    ADD CONSTRAINT bauauftraege_gebaeude_id_fkey FOREIGN KEY (gebaeude_id) REFERENCES public.gebaeude(id) ON DELETE CASCADE;

ALTER TABLE ONLY public.bauauftraege
    ADD CONSTRAINT bauauftraege_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.gebaeude
    ADD CONSTRAINT gebaeude_typ_fkey FOREIGN KEY (typ) REFERENCES public.gebaeude_typen(id);

ALTER TABLE ONLY public.gebaeude
    ADD CONSTRAINT gebaeude_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE POLICY "Eigene Bauaufträge lesen" ON public.bauauftraege FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Eigene Gebäude lesen" ON public.gebaeude FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Gebäudetypen lesen" ON public.gebaeude_typen FOR SELECT TO authenticated USING (true);

ALTER TABLE public.bauauftraege ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.gebaeude ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.gebaeude_typen ENABLE ROW LEVEL SECURITY;
