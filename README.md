# GIFTED

An iPhone app that finds gift ideas and prints them on a gift receipt. Tell it who the gift is for, their age, the occasion, the vibe and your budget, and it prints five picks you can order online or find in a shop nearby.

The repo has three parts:

- **`ios/`** is the SwiftUI app (iOS 17 and up).
- **`supabase/`** holds the online server: the `gift-picks` Edge Function, which checks the person is signed in, caps receipts at 25 a day per person, and asks the Claude API for ideas. The app uses it by default.
- **`server/`** is the same gift finder as a small Node server, for testing on your Mac. The API key lives on the server, never in the app.

## The online server

The app calls `https://<project>.supabase.co/functions/v1/gift-picks` with the signed-in person's token. It needs one secret, added once in the Supabase dashboard under **Edge Functions > Secrets**:

- `ANTHROPIC_API_KEY`: a key from platform.claude.com.

Optional: `GIFT_DAILY_LIMIT` changes the 25-a-day cap. In the app, **Account > Server > Test connection** says whether the key is set.

## Run it on your Mac (testing)

In the app, turn on **Account > Server > Use my Mac's server** to use the Node server below instead of the online one.

You need a Mac with Xcode 16 or newer and Node 20 or newer.

### 1. Start the server

```bash
cd server
npm install
cp .env.example .env
```

Open `server/.env` and set:

- `APP_TOKEN` to any long random string. The app sends it with every request.
- Your Claude API credentials. Either sign in once from this folder:

  ```bash
  ant auth login   # or set ANTHROPIC_API_KEY in .env
  ```

  or remove the `#` in front of `ANTHROPIC_API_KEY` and paste a key from platform.claude.com.

Then start it:

```bash
npm run dev
```

Check it at http://localhost:8787/health. It should say `{"ok":true}`.

When it starts, the server prints the addresses to use: `localhost` for the Simulator, and your Mac's Wi-Fi address for a real iPhone. Leave this Terminal window open while you use the app. If you press Print and see "can't sign in to Claude yet", run `ant auth login` in the `server` folder (or set `ANTHROPIC_API_KEY` in `.env`) and start the server again.

### 2. Run the app

1. Open `ios/Gifted.xcodeproj` in Xcode.
2. Pick an iPhone simulator and press Run.
3. In the app, tap the round account button at the top of the Gift screen. Under **Server**, set the token to the same `APP_TOKEN` from `server/.env`, then tap **Test connection**.

To run it on your own iPhone:

1. Click the Gifted target, open **Signing & Capabilities**, and pick your team. A free Apple ID works.
2. Plug in the phone, pick it in Xcode and press Run.
3. In the app's account screen, set **Server > Address** to the iPhone address the server printed, like `http://192.168.1.20:8787`, and tap **Test connection**. The phone and the Mac need to be on the same Wi-Fi. Allow GIFTED to find devices on your local network when the phone asks.

The starting address and token also live in `ios/Gifted/App/Config.swift`.

## What's in the app

- **Welcome:** Tag waves hello. The nav bar shows up once you start.
- **Gift:** the home screen, then the Ask questions in 3 steps (who and who they are to you, the occasion, then the vibe, budget and optional details), then the printed receipt. Sign-in comes while the receipt prints.
- **Account:** your name, sign-in with Apple, Google or email, syncing, the server address and token with a connection test, and a button to delete all your data.
- **Saved:** receipts you kept.
- **Nearby:** a map of shops for a pick, or for quick categories like florists and bookstores.
- **People:** birthdays and big days in order, each person's page, and their saved receipts. Add people by hand or from Contacts (birthdays come along). Press and hold someone to edit or delete them.

Your people and receipts stay on the phone.

## Notes

- **Sign-in:** people can continue with Apple, continue with Google, or use an email and password (create an account, sign in, reset a forgotten password). There's also a one-time email sign-in link. Accounts and syncing run on Supabase (project GIFTED). Each person's people and receipts live in the `people` and `receipts` tables, and each account can only see its own rows. The address and public key are in `ios/Gifted/Services/SupabaseClient.swift`.
- **Apple setup:** in Xcode, open **Signing & Capabilities**, pick your paid Apple Developer team, press **+ Capability** and add **Sign in with Apple**. In Supabase, **Authentication > Sign In / Providers > Apple** is on with `com.jmatinyan.gifted` as the client ID.
- **Google setup:** in Google Cloud Console, make an OAuth client of type **Web application** with the redirect URI `https://sbadxyxnokkuvbyjcpjc.supabase.co/auth/v1/callback`. Put its client ID and secret in Supabase under **Authentication > Sign In / Providers > Google**. The app comes back from Google through `gifted://auth-callback`, which is listed under **Authentication > URL Configuration > Redirect URLs**.
- **Emails:** the welcome, sign-in link and password reset emails use Supabase's built-in templates. Each has a link that opens GIFTED on the iPhone (`gifted://auth-callback`, registered in `ios/Gifted-Info.plist`), and the app finishes signing in. Tap the link on the same iPhone that has the app. Supabase's built-in sender only sends a few emails an hour, which is fine for testing. To change the wording of the emails or send more, add your own email sender under **Authentication > Emails > SMTP Settings**.
- **Contacts:** the app uses the iPhone's own contact picker, so it only sees the people you tap and doesn't ask to read your whole address book.
- **If a request is declined:** the server turns on the Claude API's automatic fallback, so if the main model declines a request for a safety reason, the API retries on its default backup model.
- **Rate limit:** the server allows 30 requests an hour from one address. Change `RATE_LIMIT_PER_HOUR` in `.env`.
- **Fonts:** the app uses the system serif and monospaced fonts in place of Fraunces and IBM Plex Mono. Bundling the real fonts is a later step.
- **App Store name:** "Gifted - Gift List Manager" already exists, so the listing will need a longer name, like "Gifted: Gift Ideas".
- **Before shipping:** put the server on a host with https, and remove `NSAllowsLocalNetworking` from `ios/Gifted-Info.plist`.

## Next up

- Birthday widgets for the Home Screen
- Bundled fonts
- Reminders before each person's big day
