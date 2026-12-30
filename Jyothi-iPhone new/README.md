# Jyothi Engineering College

An iPhone timetable for Semester IV, Artificial Intelligence & Data Science, AD B, room WAB 407. The schedule starts on 7 December 2026. It uses Kerala time (IST) even if you travel. Supports iPhone running iOS 17 or later, with [native Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) on iOS 26 and later.

## Try the glass animations

- In **Today**, tap the current class or an upcoming period. On iOS 18 and later, class details zoom out of that card. When a period ends, the countdown updates and any upcoming break appears beneath the new class.
- In **Week**, tap or drag across the weekdays to move the glass highlight. In **Ask**, start typing to separate the send button from the text field. Clear the text to bring them together again.
- On iOS 26 and later, these controls use Apple's interactive glass and morphing transitions. Older versions use translucent materials and spring animations. The app respects **Settings → Accessibility → Motion → Reduce Motion**.

If you already uploaded the ZIP, replace it in the same directory with the new `Jyothi-iPhone.zip` and commit. For an extracted repository, update the project files instead. The workflow is unchanged.

## Build on GitHub from Windows

**The quickest browser upload uses two files.** Keep the ZIP filename exactly as supplied.

1. [Create a private repository](https://github.com/new). Use the default branch **main**. The app includes faculty names and classroom details.
2. Upload **Jyothi-iPhone.zip** to the top level of the repository and commit. Keep it zipped for this method.
3. Select **Add file → Create new file**. Enter `.github/workflows/iphone.yml` as the filename, including the leading dot. Open the supplied **iphone.yml** in a text editor, copy its entire contents into GitHub and commit to **main**. GitHub will extract the project during each build.
4. Open **Actions → Build iPhone IPA**. The first push starts an unsigned test build. To start another, choose **Run workflow**. The optional previews switch runs an iPhone simulator and saves Today, Week and Ask screenshots. It takes extra runner time.
5. Open the completed run and download **Jyothi-unsigned** under **Artifacts**. Extract that downloaded artifact ZIP to find `Jyothi-unsigned.ipa`. The workflow retains artifacts for seven days. Actions usage counts against your GitHub plan.

**For an editable repository**, extract the source ZIP locally and commit its contents with GitHub Desktop or Git, including `.github/workflows/iphone.yml`. Check that `Jyothi.xcodeproj`, `Jyothi`, `Scripts`, `Tests` and `.github` sit at the repository root. In that case skip the separate workflow file and ZIP upload. The workflow prefers the extracted project.

## Install on an iPhone

**The unsigned IPA needs Apple signing before installation.** An unsigned build lets you check the source compiles without adding any secrets. Downloading an IPA in Safari alone won’t install it.

### Signed GitHub build

Use this path with your own Apple Developer Program credentials. Create an explicit App ID, register your iPhone and make a matching [Ad Hoc](https://developer.apple.com/help/account/provisioning-profiles/create-an-ad-hoc-provisioning-profile) or [Development](https://developer.apple.com/help/account/provisioning-profiles/create-a-development-provisioning-profile) profile. Export the matching Apple Distribution or Apple Development certificate **and private key** as a password-protected `.p12`. The workflow reads your Team ID and bundle ID from the profile. A wildcard or App Store profile will fail validation.

Under **Settings → Secrets and variables → Actions → New repository secret**, add the three values below. Only use a repository you control. Keep signing material private. Never commit these files, paste them into a workflow, or share them in chat. See [GitHub’s Xcode signing guide](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications).

| Secret name | Value |
| --- | --- |
| `IOS_P12_BASE64` | Base64 text of the exported .p12 file |
| `IOS_P12_PASSWORD` | Password used when exporting that .p12 |
| `IOS_PROFILE_BASE64` | Base64 text of the .mobileprovision file containing your registered phone |

To copy a value on Windows, open PowerShell in the folder containing the file and substitute the right filename. Run one command at a time and paste into the corresponding secret before running the next. Clear your clipboard afterward.

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path '.\MyCertificate.p12').Path)) | Set-Clipboard
[Convert]::ToBase64String([IO.File]::ReadAllBytes((Resolve-Path '.\MyProfile.mobileprovision').Path)) | Set-Clipboard
```

Go to **Actions → Build iPhone IPA → Run workflow**, enable signing and run it on your trusted default branch. Download **Jyothi-signed**, unzip it and install `Jyothi-signed.ipa` on your registered phone using [Apple’s installation instructions](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices). Signed builds validate the embedded profile and code signature. Routine pushes always use the unsigned path.

### Build directly with Xcode

On a Mac with Xcode 26 or later, open `Jyothi.xcodeproj`, select the **Jyothi** target, set a unique bundle ID, choose your Team under **Signing & Capabilities**, select your connected iPhone and press Run. This route keeps signing credentials on your Mac.

## Set up the app

1. On **Today**, tap the bell or **Set up class reminders**. Choose your Monday lab, Tuesday lab and elective. Until you choose, both alternatives appear.
2. Tap **Enable class reminders**, then **Allow**. In iPhone notification settings, enable Lock Screen and Banners. Try **Send a test in 6 seconds**. Focus, Scheduled Summary and device settings can delay or silence alerts.
3. Tap a class for its full name, subject code, teacher, hour and duration. Open **Week** and swipe between class days. The Friday lunch break runs from 12:30 PM to 1:50 PM. Friday afternoon periods last 40 minutes.
4. In **Ask**, try “What’s next?”, “Who teaches DBMS?”, “Friday at 2 pm”, “How long is left?” or “Period 3 on Thursday”. The offline English assistant uses timetable rules. It has no external AI service, sign-in or API key. Chat messages stay in memory, and your selections are saved locally.

### Reminders

**Every period** is the default. Each period gets a warning five minutes before it ends and a second alert at the bell with the next class, teacher and start time. After period seven you see the next school day’s first class. At a break, the alert shows the next actual start time.

A complete week needs 70 alerts. To stay within the [iOS pending notification limit](https://developer.apple.com/documentation/uikit/uilocalnotification), the app schedules the next 62 alerts and one refill reminder, leaving room for a test. It checks on launch, on returning to the foreground and after changes. It also [requests background refresh](https://developer.apple.com/documentation/uikit/using-background-tasks-to-update-your-app), which iOS schedules at its discretion. **Open the app every few class days** to ensure coverage. The bell panel shows the current end of coverage.

**Combine consecutive periods** treats each continuous lab, Honour / Minor / Remedial session and Skill Enhancement session as one block. This fits 56 repeating alerts in a week. The Today and Week screens still show individual bell times. Selecting only one alert type also allows automatic weekly repetition.

### Timetable assumptions

- The class grid determines the assigned teacher. T and R are retained as printed. The sheet gives no teacher for Honour / Minor / Remedial or Skill Enhancement. WAB 407 is the assigned classroom. Separate lab rooms are unspecified.
- The grid shows 25ADT415 / 412. The subject list shows 25ADT41N for Data Science Privacy and Ethics. The app displays the discrepancy and lets you choose by name.
- The schedule repeats Monday to Friday. Holidays, exams, substitutions and the end of term are absent from the sheet. Switch off reminders when classes stop.
- The supplied crest was redrawn for small-screen clarity using the built-in image tool. The tagline and year below the wreath were removed. The 1024 × 1024 icon is `Jyothi/Assets.xcassets/AppIcon.appiconset/AppIcon.png`. This is a personal timetable project.

## Project checks

Each Actions build runs `Tests/main.swift` against the real Swift timetable and bot code before compiling the iPhone target. It checks all five weekdays, boundary times, lab selections, elective choices, both alert modes and weekend rollover. The IPA packaging step checks the arm64 executable, bundled resources and ZIP integrity. Optional simulator screenshots run after the IPA is saved.

To run the logic checks on a Mac, from the project folder run

```sh
xcrun swiftc -swift-version 5 Jyothi/Schedule.swift Jyothi/Assistant.swift Tests/main.swift -o /tmp/jyothi-checks
/tmp/jyothi-checks
```

The class data lives in `Jyothi/Timetable.json`. Keep five teaching days of seven entries each. Time ranges use 24-hour HH:mm values. Update the matching expectations in `Tests/main.swift` when the department changes the timetable.

<details>
<summary>Icon restoration prompt</summary>

Restore the supplied Jyothi Engineering College logo for a square 1024 × 1024 iPhone app icon. Remove everything below the wreath and TET oval, including the tagline and year. Center only the crest on pure opaque white, occupying about 82% of the height. Preserve the exact original design and the text “JYOTHI ENGINEERING COLLEGE”, “LEAD KINDLY LIGHT” and “TET”. Reproduce the red oval, orange outline torch, blue atom with two electrons, green wreath and black TET oval with smooth, crisp, slightly strengthened lines. Keep the original typography, color and proportions. No additional text, border, shadows, gradients, rounded corners or mockup.

</details>
