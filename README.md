# Chatly – WhatsApp-achtige chatwebsite

React + Vite + Supabase starterproject met:
- Account aanmaken en inloggen
- Privéberichten en realtime groepschats
- Gebruikersnamen met basisfilter tegen scheldwoorden
- Profielfoto uploaden
- Emoji-kiezer
- Online/offline-status via Supabase Realtime Presence
- Zoekfunctie voor mensen en groepen

## 1. Benodigdheden
- GitHub-account
- Node.js (LTS): https://nodejs.org/
- Gratis Supabase-project: https://supabase.com/

## 2. Database instellen
1. Maak een Supabase-project.
2. Open **SQL Editor → New query**.
3. Plak de volledige inhoud van `supabase.sql` en klik op **Run**.
   Dit maakt de tabellen, beveiligingsregels en de publieke `avatars`-bucket aan.
4. Open **Project Settings → API**. Kopieer de Project URL en anon/public key.

## 3. Lokaal starten
Open deze map in VS Code. Maak naast `package.json` een bestand `.env` met:

```env
VITE_SUPABASE_URL=https://JOUW-PROJECT.supabase.co
VITE_SUPABASE_ANON_KEY=JOUW_ANON_PUBLIC_KEY
```

Open de terminal:

```bash
npm install
npm run dev
```

Open de localhost-link die Vite toont.

## 4. Op GitHub zetten
Maak een lege repository op GitHub, bijvoorbeeld `chatly`. Open de terminal in deze map:

```bash
git init
git add .
git commit -m "Chatly eerste versie"
git branch -M main
git remote add origin https://github.com/JOUW-GEBRUIKERSNAAM/chatly.git
git push -u origin main
```

Het `.env`-bestand staat in `.gitignore`: upload dit nooit naar GitHub.

## 5. Online zetten
GitHub bewaart je code. Voor de werkende chatapp (frontend + Supabase backend) is Vercel een eenvoudige hostingoptie:
1. Ga naar https://vercel.com/ en log in met GitHub.
2. Importeer de `chatly` repository.
3. Voeg bij Environment Variables `VITE_SUPABASE_URL` en `VITE_SUPABASE_ANON_KEY` toe.
4. Klik op Deploy.
5. Voeg je websiteadres in Supabase toe onder **Authentication → URL Configuration** bij Site URL en Redirect URLs.

## Veiligheid en moderatie
- De woordenlijst is een startfilter, geen perfecte herkenning van alle beledigingen of varianten. Breid hem uit en voeg meld-, blokkeer- en moderatiefuncties toe voordat je de site openbaar lanceert.
- Zet e-mailbevestiging aan in Supabase Auth.
- Stel spambeperking/rate limits in en maak een privacyverklaring.
- Gebruik nooit de `service_role`-sleutel in de browser. Alleen de anon/public key hoort in de frontend.
