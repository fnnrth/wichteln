# Snackwichteln

Weihnachtliche Wichtel-Seite. Teilnehmende brauchen kein Konto: Link öffnen, Namen und Ernährungshinweise eintragen, nach der Auslosung Päckchen auspacken.

| Datei | Wofür |
|---|---|
| `index.html` | die komplette Seite (GitHub Pages) |
| `supabase.sql` | Datenbank: Tabellen, Zugriffsschutz, Auslosung |
| `artifact.html` | ältere Variante als Claude Artifact (nur mit claude.ai-Konto), live unter https://claude.ai/artifact/FMH6pyJuc6WjEFGr8L8SJB |

## Einrichten (einmalig, etwa 10 Minuten)

1. Auf https://supabase.com kostenlos registrieren und ein neues Projekt anlegen (Region Frankfurt).
2. Im Projekt links auf **SQL Editor**, Inhalt von `supabase.sql` einfügen, in der vorletzten Anweisung `DEIN-BOSS-PASSWORT` durch ein langes Passwort ersetzen, **Run**.
3. Unter **Project Settings > API** die **Project URL** und den **anon public** Key kopieren und oben im Script von `index.html` bei `SUPABASE_URL` und `SUPABASE_KEY` eintragen.
4. Repo auf GitHub pushen, unter **Settings > Pages** als Quelle den Branch `main` wählen.

## Benutzen

- Link verschicken: `https://<github-name>.github.io/wichteln/`
- Boss-Zentrale: denselben Link mit `#boss` am Ende öffnen und das Boss-Passwort eingeben. Dort wird ausgelost, neu ausgelost, die Anmeldung wieder geöffnet oder jemand entfernt.
- Jede Person bekommt beim Eintragen einen Wichtel-Code (z.B. `K772-WB5F`). Der Browser merkt ihn sich. Auf einem anderen Gerät gibt man ihn über „Ich bin schon eingetragen“ ein.

## Wie die Daten geschützt sind

Die Tabellen sind per Row Level Security komplett gesperrt. Die Seite kommt nur über die Funktionen in `supabase.sql` an Daten:

- Die Teilnehmerliste liefert nur Namen. Wer wen beschenkt, gibt `wichtel_reveal` nur mit dem passenden Code heraus.
- Alles mit `admin_` im Namen prüft das Boss-Passwort (bcrypt-Hash in der Datenbank, nicht im Code).
- Eintragen kann jede Person mit dem Link, auch mehrfach. Spam entfernst du in der Boss-Zentrale.
- Das Boss-Passwort hat keinen Schutz gegen Durchprobieren, deshalb lang wählen.

Auslosung: Supabase mischt die Liste, jede Person beschenkt die nächste im Kreis. Niemand zieht sich selbst. Prüfabfrage steht am Ende von `supabase.sql`.
