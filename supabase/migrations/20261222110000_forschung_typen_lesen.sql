-- Der Forschungsbaum (Skilltree-Ansicht) liest die Stufe im Baum aus forschung_typen.
-- Die Leseregel gab es schon, es fehlte nur das Leserecht für angemeldete Spieler.
grant select on table public.forschung_typen to authenticated;
