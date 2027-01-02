# Launching on Google Play, step by step

Checked against Google's rules on 1 January 2027. Store texts and pictures are
in [STORE_LISTING.md](STORE_LISTING.md) and `graphics/`.

## 0. What is already done in the repo

- The Android build targets **Android 16 (API 36)**, which Play requires for
  new apps since 31 August 2026 (Godot 4.7's default), and is 64-bit only
  (arm64-v8a), which Play accepts.
- GitHub builds the Play file, **EvoRoguelike.aab**, on every push to main once
  the upload key secrets are set (step 2).
- Privacy policy: https://kurosatto.github.io/Game/privacy.html
- No internet permission, no ads, no purchases, no data collected. Only
  permission: vibrate.

## 1. Make a developer account (once)

1. Go to https://play.google.com/console/signup, choose **Personal**, pay the
   $25 fee and verify your identity. Verification can take a few days.
2. Personal accounts made after November 2023 must run a **closed test with at
   least 12 testers opted in for 14 days in a row** before the Production track
   unlocks. Plan for about 2-3 weeks from the first test upload to public launch.

## 2. Make the upload key (once, on your PC)

1. Double-click `tools\android\make_upload_key.bat`.
2. It makes the key in `C:\Users\<you>\EvoRoguelike-upload-key\`, opens that
   folder and the GitHub secrets page, and puts the first value on the clipboard.
3. On GitHub add 3 repository secrets: `ANDROID_KEYSTORE_BASE64` (paste),
   `ANDROID_KEYSTORE_ALIAS` (`upload`) and `ANDROID_KEYSTORE_PASSWORD` (from the
   password file).
4. **Back up that folder** (USB stick or cloud drive). Never put it in the game
   folder.
5. On GitHub open **Actions → Android build → Run workflow**. When it finishes,
   download **EvoRoguelike-google-play-aab** from the run's Artifacts and unzip it.

Note: after this, the APK on the android-latest release is signed with the new
key too, so your phone needs one uninstall and reinstall of the GitHub APK
(saves are lost on uninstall). A copy installed from Play later is signed by
Google, so switching from the GitHub APK to the Play version also needs one
reinstall.

## 3. Create the app in Play Console

**Create app**: name `Evo Roguelike`, default language English (United
Kingdom or United States), **Game**, **Free**, tick the declarations.

Free apps can never be changed to paid later.

## 4. Fill in "Set up your app" (Dashboard)

| Section | Answer |
|---|---|
| Privacy policy | `https://kurosatto.github.io/Game/privacy.html` |
| App access | All functionality is available without special access |
| Ads | No, my app does not contain ads |
| Content rating | See below |
| Target audience | **13-15, 16-17, 18 and over** (see note) |
| News app | No |
| Data safety | See below |
| Government app | No |
| Financial features | My app doesn't provide any financial features |
| Health apps | My app does not have any health features |
| Store listing | From STORE_LISTING.md |

**Target audience note:** picking ages under 13 is allowed (the game has no
ads or data collection), but it puts the app under Google's Families policy
and a stricter review. 13+ is the quicker first launch; you can add younger
ages later.

### Content rating questionnaire (IARC)

- Category: **Game** (all other types of games)
- Violence: **Yes**. Animals bite, sting and eat each other; no humans, no
  blood or gore, drawn in a sketchbook style. Answer that violence is against
  non-human, non-realistic-looking creatures, and that there is no blood, gore
  or dismemberment.
- Fear / horror: No (or "mild" if asked about dark rooms)
- Sexuality, nudity, bad language, drugs, alcohol, tobacco: No
- Gambling or simulated gambling: No
- Users interact or share content with each other: No
- Shares the user's location: No
- Digital purchases: No

Expected result: around PEGI 7 / ESRB Everyone 10+.

### Data safety form

- Does your app collect or share any of the required user data types? **No**
- That's the whole form: with "No", Play skips the data type questions.
  (Saves stay on the phone and never leave it, which does not count as
  collection.)

## 5. Closed test (the 12 testers for 14 days)

1. **Test and release → Testing → Closed testing → Create track** (or use the
   default "Alpha").
2. **Countries**: add the countries you want.
3. **Testers**: make an email list with at least 12 Google accounts (friends,
   family, your own second account counts as one). Share the opt-in link with
   them. Each must open the link, tap **Become a tester** and install from Play.
4. **Create release**: accept **Play App Signing** (Google keeps the key that
   players' copies are signed with; you only sign uploads), upload
   `EvoRoguelike.aab`, paste the release notes, **Review release → Start rollout**.
5. Keep at least 12 testers opted in for 14 days. Push updates during the test
   if you like; each push to main builds a new AAB with a higher version code.

## 6. Production

After the 14 days, **Dashboard → Apply for production**. Google asks a few
questions about the test (how you found testers, what feedback you got, what
you changed). Approval usually takes a few days. Then **Production → Create
release**, upload the newest AAB, and roll out.

## Later updates

Push to main, download the new **EvoRoguelike-google-play-aab** artifact
(kept for 90 days), upload it as a new release. For a named version bump
`config/version` in project.godot and `version/name` in export_presets.cfg,
and add `docs/release-notes/v<version>.md`.
