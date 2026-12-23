-- Modul logistik: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.routen (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    ort_nach uuid NOT NULL,
    rohstoff text NOT NULL,
    menge double precision NOT NULL,
    intervall double precision NOT NULL,
    naechste double precision NOT NULL,
    meldung text,
    CONSTRAINT routen_intervall_check CHECK ((intervall > (0)::double precision)),
    CONSTRAINT routen_menge_check CHECK ((menge > (0)::double precision))
);

ALTER TABLE public.routen ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.routen_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

CREATE TABLE public.transporte (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    ort_nach uuid NOT NULL,
    ladung jsonb NOT NULL,
    start double precision NOT NULL,
    ankunft double precision NOT NULL,
    zurueck double precision NOT NULL,
    geliefert boolean DEFAULT false NOT NULL,
    frei boolean DEFAULT false NOT NULL,
    route_id bigint
);

ALTER TABLE public.transporte ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.transporte_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.routen
    ADD CONSTRAINT routen_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.transporte
    ADD CONSTRAINT transporte_pkey PRIMARY KEY (id);

CREATE INDEX routen_user_id_idx ON public.routen USING btree (user_id);

CREATE INDEX transporte_ort_nach_idx ON public.transporte USING btree (ort_nach);

CREATE INDEX transporte_user_id_idx ON public.transporte USING btree (user_id);

ALTER TABLE ONLY public.routen
    ADD CONSTRAINT routen_ort_nach_fkey FOREIGN KEY (ort_nach) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.routen
    ADD CONSTRAINT routen_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.transporte
    ADD CONSTRAINT transporte_ort_nach_fkey FOREIGN KEY (ort_nach) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.transporte
    ADD CONSTRAINT transporte_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE public.routen ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.transporte ENABLE ROW LEVEL SECURITY;
