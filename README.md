# GymDashboard — starter v1.0

Frontend Vite + JavaScript e backend Supabase. Configurazione iniziale pensata per GitHub Pages e repository `GymDashboard/Dashboard`.

## 1. Supabase
1. Apri il progetto `sfbeuqlrfbywiqzinozs`.
2. Vai in **SQL Editor → New query**.
3. Incolla tutto `schema.sql` ed esegui una volta.
4. In **Authentication → Providers → Email**, abilita Email e conferma email secondo le tue preferenze.
5. Crea il tuo utente da **Authentication → Users → Add user**.
6. Copia il suo UUID e, nel SQL Editor, esegui `update public.user_roles set role='admin' where user_id='UUID';` sostituendo UUID.
7. In **Project Settings → API Keys**, copia la chiave **Publishable** (prefisso `sb_publishable_`). Non usare Secret/service_role.

> Se hai già creato l'utente prima di eseguire `schema.sql`, il trigger non può creare retroattivamente il profilo/ruolo. Dopo lo schema, esegui questo SQL sostituendo UUID: `insert into public.profiles(id,display_name) values ('UUID','Amministratore') on conflict do nothing; insert into public.user_roles(user_id,role) values ('UUID','admin') on conflict (user_id) do update set role='admin';`

## 2. Configura il frontend
Apri `src/config.js` e sostituisci `INSERISCI_LA_TUA_SB_PUBLISHABLE_KEY` con la chiave Publishable. Il Project URL è già impostato. Non inserire password o chiavi Secret.

## 3. Pubblica su GitHub Pages
Carica tutti i file di questa cartella nella root della repository `Dashboard`, sul branch `main`. In GitHub vai in **Settings → Pages → Build and deployment → Source** e scegli **GitHub Actions**. Il workflow pubblica automaticamente ad ogni push.

URL previsto: `https://gymdashboard.github.io/Dashboard/`.

## 4. Test locale
Installa Node.js LTS, poi nella cartella del progetto esegui `npm install` e `npm run dev`.

## Stato
Questa è una base funzionante per autenticazione, sessione utente, panoramica personale e lettura di alcuni dati. Le pagine Allenamenti, Programmi, Progressi e Catalogo sono ancora predisposte, non implementate completamente. Prima dell'uso reale occorre testare le policy RLS con due utenti distinti e completare le funzioni mancanti. La schermata pubblica del PC palestra richiederà una RPC/Edge Function dedicata che esponga solo dati esplicitamente autorizzati; non va realizzata rendendo pubbliche le tabelle personali.
