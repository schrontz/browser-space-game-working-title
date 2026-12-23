-- Modul planeten: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Der Satellit eines Spielers: fertig = Ende der Bauzeit, zeit = bis hierhin gerechnet (null = noch im Bau),
-- fortschritt = Anteil des Planeten, der aufgedeckt ist (0 bis 1)
CREATE TABLE public.satelliten (
    user_id uuid NOT NULL,
    fertig double precision NOT NULL,
    zeit double precision,
    fortschritt double precision DEFAULT 0 NOT NULL
);

-- Was der Satellit findet: Kontinent nr ist entdeckt, sobald sein Fortschritt „ab“ erreicht
CREATE TABLE public.planet_funde (
    user_id uuid NOT NULL,
    nr integer NOT NULL,
    zone text NOT NULL,
    groesse text NOT NULL,
    ab double precision NOT NULL
);

ALTER TABLE ONLY public.planet_funde
    ADD CONSTRAINT planet_funde_pkey PRIMARY KEY (user_id, nr);

ALTER TABLE ONLY public.satelliten
    ADD CONSTRAINT satelliten_pkey PRIMARY KEY (user_id);

ALTER TABLE ONLY public.planet_funde
    ADD CONSTRAINT planet_funde_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE ONLY public.satelliten
    ADD CONSTRAINT satelliten_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE public.planet_funde ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.satelliten ENABLE ROW LEVEL SECURITY;
