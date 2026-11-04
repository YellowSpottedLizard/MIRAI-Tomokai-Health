# Tandem demo: setup for live mode

The demo is one file, `index.html`. With no settings filled in it runs in **rehearsal mode**: everything works on one device, and sample people fill the groups. For the conference, **live mode** lets everyone in the room join from their phones. It needs two free services: a small database (Supabase) and a place to host the page (GitHub Pages). Setup takes about 20 minutes.

## 1. Create the database (Supabase, free)

1. Sign up at supabase.com and create a new project. Pick a region close to the audience; for Fukuoka, choose Tokyo (Northeast Asia).
2. Open **SQL Editor**, start a new query, and paste in the whole of `supabase-setup.sql`.
3. On the last line, replace `CHANGE-THIS-PIN` with your own presenter PIN (8 or more characters). Click **Run**.
4. Go to **Project Settings → API** (called "API Keys" in newer dashboards). Copy two values:
   - the **Project URL**, e.g. `https://abcdefgh.supabase.co`
   - the **publishable** key (older projects call it the **anon public** key). Never use the secret or service_role key.

The publishable key is safe to put in a public page. The tables are locked, so the page can only call the demo's own functions, and every presenter action needs the PIN.

**Free projects pause after about a week without activity.** Open the dashboard a few days before the event and restore the project if it has paused, then run a test.

## 2. Put the settings into the page

Open `index.html` in a text editor and search for `SETTINGS`. Fill in:

```js
supabaseUrl: 'https://abcdefgh.supabase.co',
supabaseKey: 'sb_publishable_...',
```

`appName` on the line above changes the name everywhere once you pick the new name. Also change it in the `<title>` near the top of the file.

## 3. Host the page (GitHub Pages, free)

1. On github.com, create a new **public** repository, for example `demo`.
2. Upload `index.html` to it (Add file → Upload files → Commit).
3. Go to **Settings → Pages**. Under "Build and deployment", choose **Deploy from a branch**, branch `main`, folder `/ (root)`, and save.
4. After a minute the page is live at `https://<your-username>.github.io/demo/`.

Any static host works (Netlify, Cloudflare Pages, a university web server).

## 4. Run it

- **Projector:** open `https://<your-username>.github.io/demo/#screen` and enter the PIN. A new session starts, and the QR code points to it.
- **Audience:** they scan the QR code, answer 10 questions, read their plan, and tap **Meet your group**. Their phone then waits for the groups.
- **Form groups:** click when most people have finished. Everyone's phone shows their group, its members, time and place, a step-by-step first meeting, and the peer champion.
- **Back to joining** reopens the session. **New session** starts a clean one with a new QR code.
- **After the event:** click **Delete all data** twice. This removes every name and answer.

**Add 12 sample people** works in both modes. Use it to rehearse with only a few phones, or to fill out small groups during the demo.

## Before the event

- Test with 3–4 phones, on both mobile data and the venue wifi.
- Keep the presenter laptop awake and plugged in.
- Record a short screen video of the whole flow as a backup in case the network fails.
- Ask Yuki and Sania to read through the Japanese text, and a Swedish speaker the Swedish text.

## What is stored

For each person: the first name they type, their language, and their answers to the 10 questions. There is no email, no health data and no login. Everything stays in your Supabase project until you delete it.
