-- Modul kern: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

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

ALTER TABLE ONLY public.spielstaende
    ADD CONSTRAINT spielstaende_pkey PRIMARY KEY (user_id);

ALTER TABLE ONLY public.spielstaende
    ADD CONSTRAINT spielstaende_spieler_fkey FOREIGN KEY (spieler) REFERENCES auth.users(id) ON DELETE CASCADE;

CREATE POLICY "Eigenen Spielstand lesen" ON public.spielstaende FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

ALTER TABLE public.spielstaende ENABLE ROW LEVEL SECURITY;
