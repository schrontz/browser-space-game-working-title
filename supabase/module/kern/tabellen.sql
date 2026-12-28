-- Modul kern: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.regeln (
    bereich text NOT NULL,
    name text NOT NULL,
    modul text NOT NULL,
    wert jsonb NOT NULL,
    beschreibung text,
    CONSTRAINT regeln_bereich_check CHECK ((bereich = ANY (ARRAY['spiel'::text, 'kontinent'::text, 'netz'::text, 'planet'::text, 'sonnensystem'::text, 'lore'::text])))
);

CREATE TABLE public.spielstaende (
    user_id uuid NOT NULL,
    vorrat jsonb NOT NULL,
    spielzeit double precision DEFAULT 0 NOT NULL,
    echtzeit timestamp with time zone DEFAULT now() NOT NULL,
    zeitfaktor integer DEFAULT 1 NOT NULL,
    ringe integer DEFAULT 3 NOT NULL,
    angelegt timestamp with time zone DEFAULT now() NOT NULL,
    forschungspunkte double precision DEFAULT 0 NOT NULL,
    spieler uuid NOT NULL,
    schwerpunkt text,
    schwerpunkt_ab double precision,
    CONSTRAINT spielstaende_zeitfaktor_check CHECK ((zeitfaktor = ANY (ARRAY[1, 10, 100])))
);

-- Zwischenspeicher der Bilanz je Siedlung: teure Werte (Stromnetz, Umwelt, Boni, Forschungslimit), siehe _basis.
-- Darf jederzeit geleert werden, dann wird einfach neu gerechnet. Der Browser liest sie nicht.
CREATE TABLE public.bilanz_basis (
    ort uuid NOT NULL,
    abdruck text NOT NULL,
    basis jsonb NOT NULL
);

ALTER TABLE ONLY public.bilanz_basis
    ADD CONSTRAINT bilanz_basis_pkey PRIMARY KEY (ort);

ALTER TABLE ONLY public.regeln
    ADD CONSTRAINT regeln_pkey PRIMARY KEY (bereich, name);

ALTER TABLE ONLY public.spielstaende
    ADD CONSTRAINT spielstaende_pkey PRIMARY KEY (user_id);

ALTER TABLE ONLY public.bilanz_basis
    ADD CONSTRAINT bilanz_basis_ort_fkey FOREIGN KEY (ort) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.spielstaende
    ADD CONSTRAINT spielstaende_spieler_fkey FOREIGN KEY (spieler) REFERENCES auth.users(id) ON DELETE CASCADE;

CREATE POLICY "Eigenen Spielstand lesen" ON public.spielstaende FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

CREATE POLICY "Spielwerte lesen" ON public.regeln FOR SELECT TO anon, authenticated USING (true);

ALTER TABLE public.bilanz_basis ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.regeln ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.spielstaende ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.bilanz_basis FROM anon, authenticated;

GRANT SELECT ON TABLE public.regeln TO anon;
GRANT SELECT ON TABLE public.regeln TO authenticated;


--
