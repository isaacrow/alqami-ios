# Deploying Alqami in the museum

There are three ways to get Alqami to visitors and staff. Most museums use all three: the **App Store** for
visitors' own phones, **TestFlight** for the staff pilot first, and **museum-owned iPads** locked to the app.

## 0. What you need first (one time)

| What | Who | Why |
|---|---|---|
| Apple Developer Program membership (99 USD/year), as the museum (organisation, needs a D-U-N-S number) or as you | You / the museum | Signing, TestFlight, App Store, App Clip, NFC |
| Written agreement with the Al-Abbas Holy Shrine / Al-Kafeel Museum | The museum | Use of the collection's images, records and 3D models; text review; credits; removal on request |
| Written consent from the heirs of al-Jawahiri and al-Waili | You | Their works are under Iraqi copyright (life + 50 years); al-Mutanabbi is public domain |
| Religious review of the al-Waili character and of manuscript texts | The shrine's scholars | Personas never give rulings, never voice the Prophet, the Imams or al-Abbas, never recite Qur'an from memory |
| A Gemini key keeper (Alqami 8's Cloudflare worker, `worker/token-worker.js`) | You | Arabic conversations: Apple Intelligence does not speak Arabic yet |

## 1. TestFlight (the staff pilot) — start here

1. In **App Store Connect**, create the app: bundle ID `net.alqami.app`, primary language Arabic. Register the App
   Clip's bundle ID `net.alqami.app.Clip` too.
2. **Users and Access › Integrations › App Store Connect API › Keys**: create a key with the *App Manager* role.
   Download the `.p8` file (only once). Note the Key ID and the Issuer ID.
3. In the GitHub repository, **Settings › Secrets and variables › Actions**, add:
   `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_KEY_P8` (the `.p8` file, base64-encoded:
   `base64 -i AuthKey_XXXX.p8`).
4. **Actions › TestFlight › Run workflow**, with a build number (1, then 2, 3…). It builds, signs and uploads.
5. In App Store Connect › TestFlight, add museum staff as testers. They install the TestFlight app and Alqami.
6. Test for two weeks in the galleries: the Lens on the real objects, QR and NFC labels, the characters' voices,
   Shared AR, Kiosk mode, offline (turn on Airplane mode), and during busy hours.

## 2. App Store (visitors' own phones)

1. Fill in the listing from `docs/APP_STORE.md` (Arabic and English text, keywords, screenshots on an iPhone).
2. **Privacy policy URL:** publish `docs/privacy.html` (the AR site workflow puts it at `<site>/privacy.html`).
3. **App Privacy:** "Data not collected". If Gemini is on, declare that audio and text go to Google for answers.
4. Review notes: say the characters are labelled AI recreations, and list the shrine's agreement.
5. Submit the TestFlight build for review. Typical review: 1–3 days.

## 3. Museum iPads (kiosks in the galleries)

**Simple, a few iPads:**
1. Install Alqami (TestFlight or App Store).
2. In Alqami: globe menu › **Museum kiosk mode**: set a staff PIN and the idle time. Visitors then see only visitor
   features; after the idle time everything closes and a welcome screen invites the next visitor. To leave: hold the
   logo on the welcome screen for 3 seconds and type the PIN.
3. Lock the iPad to Alqami: **Settings › Accessibility › Guided Access** on, then triple-click the side button in Alqami.
4. Keep them charging on stands; turn on **Auto-Lock: Never** while in Guided Access.

**Many iPads (recommended for the whole museum):** Apple Business Manager (free) + an MDM (e.g. Jamf, Mosyle,
Kandji). Assign Alqami as an app, push it to every iPad, and lock them with **Single App Mode** — they boot straight
into Alqami and updates install themselves.

## 4. In the galleries

- **QR labels:** run **Actions › AR site** (turn on GitHub Pages first) and print `labels.html`. Visitors without
  the app get the 3D model in AR Quick Look; with the app, the Lens shows the record and the model on the code.
- **NFC labels:** NTAG213/215 stickers holding the object's AR-site link (write them with any NFC writer app).
- **Museum numbers:** the in-app keypad opens an object from the number on its label — print the numbers large.
- **Wi-Fi:** the app works offline (every model is inside). Wi-Fi only helps Gemini conversations.
- **Signs at the door:** "Scan for the museum in AR — no app needed" with one QR. Staff demos at the entrance
  raise use far more than posters.

## 5. Updates

Every push to `main` builds a test `.ipa` (Actions › iOS). For the App Store and TestFlight, run **TestFlight** again
with a higher build number. New objects and models: update `artifacts.json`, run **Artifact models**, then build.
