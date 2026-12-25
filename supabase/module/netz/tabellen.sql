-- Modul netz: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

CREATE TABLE public.netz (
    user_id uuid NOT NULL,
    q integer NOT NULL,
    r integer NOT NULL,
    trasse integer DEFAULT 0 NOT NULL,
    weg integer DEFAULT 0 NOT NULL,
    CONSTRAINT netz_trasse_check CHECK (((trasse >= 0) AND (trasse <= 2))),
    CONSTRAINT netz_weg_check CHECK (((weg >= 0) AND (weg <= 3)))
);

ALTER TABLE ONLY public.netz
    ADD CONSTRAINT netz_pkey PRIMARY KEY (user_id, q, r);

ALTER TABLE ONLY public.netz
    ADD CONSTRAINT netz_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

CREATE POLICY "Eigenes Netz lesen" ON public.netz FOR SELECT TO authenticated USING ((( SELECT auth.uid() AS uid) = user_id));

ALTER TABLE public.netz ENABLE ROW LEVEL SECURITY;
