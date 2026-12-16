# GIFTED

An iPhone app that finds gift ideas and prints them on a gift receipt. Tell it who the gift is for, their age, the occasion, the vibe and your budget, and it prints five picks you can order online or find in a shop nearby.

The repo has two parts:

- **`ios/`** is the SwiftUI app (iOS 17 and up).
- **`server/`** is a small Node server that asks the Claude API for gift ideas. The API key lives here, never in the app.

## Run it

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

### 2. Run the app

1. Open `ios/Gifted.xcodeproj` in Xcode.
2. In `ios/Gifted/App/Config.swift`, set `appToken` to the same `APP_TOKEN` from `server/.env`.
3. Pick an iPhone simulator and press Run.

To run it on your own iPhone:

1. Click the Gifted target, open **Signing & Capabilities**, and pick your team. A free Apple ID works.
2. In `Config.swift`, change `serverURL` from `localhost` to your Mac's address on the same Wi-Fi, like `http://192.168.1.20:8787`. You can find it in System Settings > Wi-Fi > Details.
3. Plug in the phone, pick it in Xcode and press Run.

## What's in the app

- **Gift:** the home screen, then the Ask form (who, who they are to you, age, occasion, up to three vibes, budget, details), then the printed receipt.
- **Saved:** receipts you kept.
- **Nearby:** a map of shops for a pick, or for quick categories like florists and bookstores.
- **People:** birthdays and big days in order, each person's page, and their saved receipts.

Your people and receipts stay on the phone.

## Notes

- **Sign-in:** Sign in with Apple is built in. To turn it on, open **Signing & Capabilities**, press **+ Capability** and add **Sign in with Apple**. That needs a paid Apple Developer account. Without it, the app still works and people can skip sign-in. Google and email sign-in show as "Soon".
- **If a request is declined:** the server turns on the Claude API's automatic fallback, so if the main model declines a request for a safety reason, the API retries on its default backup model.
- **Rate limit:** the server allows 30 requests an hour from one address. Change `RATE_LIMIT_PER_HOUR` in `.env`.
- **Fonts:** the app uses the system serif and monospaced fonts in place of Fraunces and IBM Plex Mono. Bundling the real fonts is a later step.
- **App Store name:** "Gifted - Gift List Manager" already exists, so the listing will need a longer name, like "Gifted: Gift Ideas".
- **Before shipping:** put the server on a host with https, and remove `NSAllowsLocalNetworking` from `ios/Gifted-Info.plist`.

## Next up

- Google and email sign-in
- Birthday widgets for the Home Screen
- Importing birthdays from Contacts
- Bundled fonts
- Reminders before each person's big day
