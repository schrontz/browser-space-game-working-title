-- Modul lore: Tabellen, Schlüssel, Indizes und Zugriffsregeln.
-- Aktueller Stand. Bei Änderungen diese Datei anpassen UND eine Migration anlegen;
-- die Prüfung module_pruefen.sh stellt sicher, dass beides dasselbe ergibt.

-- Alle Schnipsel der Geschichte. Im Repo stehen nur Platzhalter, die echten Texte werden direkt in Supabase geladen,
-- damit niemand die Geschichte vorab auf GitHub lesen kann. Der Browser hat kein Leserecht, er bekommt nur Gefundenes.
-- wort{3} in Titel, Quelle oder Text heißt: erst ab Stufe 3 der Alten Sprache lesbar.
CREATE TABLE public.lore_schnipsel (
    stufe integer NOT NULL,
    nummer integer NOT NULL,
    titel text NOT NULL,
    quelle text,
    text text NOT NULL
);

-- Was ein Spieler gefunden hat und in welcher Höhle. Nur Technik (Stufe 3): rabatt_stufe ist die Forschungsstufe, für die der
-- Rabatt verbraucht ist, punkte sind die Forschungspunkte, wenn es nichts mehr zu verbilligen gab. Beides leer: Rabatt ist noch offen.
CREATE TABLE public.lore_funde (
    id bigint NOT NULL,
    user_id uuid NOT NULL,
    stufe integer NOT NULL,
    nummer integer NOT NULL,
    nr integer NOT NULL,
    x integer NOT NULL,
    y integer NOT NULL,
    gelesen boolean DEFAULT false NOT NULL,
    rabatt_stufe integer,
    punkte integer
);

ALTER TABLE public.lore_funde ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY (
    SEQUENCE NAME public.lore_funde_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1
);

ALTER TABLE ONLY public.lore_schnipsel
    ADD CONSTRAINT lore_schnipsel_pkey PRIMARY KEY (stufe, nummer);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_pkey PRIMARY KEY (id);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_hoehle_key UNIQUE (user_id, nr, x, y);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_schnipsel_key UNIQUE (user_id, stufe, nummer);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_schnipsel_fkey FOREIGN KEY (stufe, nummer) REFERENCES public.lore_schnipsel(stufe, nummer);

ALTER TABLE ONLY public.lore_funde
    ADD CONSTRAINT lore_funde_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.spielstaende(user_id) ON DELETE CASCADE;

ALTER TABLE public.lore_schnipsel ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.lore_funde ENABLE ROW LEVEL SECURITY;
