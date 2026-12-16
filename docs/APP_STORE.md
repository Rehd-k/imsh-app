# App Store Connect pack — IMSH Patient

Copy the fields below into App Store Connect. Fill every `[PLACEHOLDER]` before you submit.

- App name: **IMSH Patient**
- Bundle ID: `com.jointhevessel.imsh-patients`
- SKU: `imsh-patient-ios`
- Primary language: English (U.K.)
- Category: Medical
- Secondary category: Health & Fitness
- Version in this repo: `0.1.3` (build `11`)
- Privacy policy: `https://www.imsh.ng/privacy`
- Terms: `https://www.imsh.ng/terms`
- Support URL: `https://www.imsh.ng/contact`
- Marketing URL: `https://www.imsh.ng`

Use the **www** host in App Store Connect. As of this check, apex `imsh.ng` has no DNS A record, so `https://imsh.ng/privacy` does not open. After you add an apex record that serves the same site, you may switch the URLs back.
- Support email: `ibomspecialisthospitaluyo@gmail.com`
- Support phone: `(+234) 802-5001-790`

Legal pages and the production API must be live before review. Confirm:

- `https://www.imsh.ng/privacy`
- `https://www.imsh.ng/terms`
- `https://api.imsh.ng/health`
- `https://api.imsh.ng/server-time`

---

## Listing text

### Name (30 characters max)

```
IMSH Patient
```

### Subtitle (30 characters max)

```
Hospital records on your phone
```

### Promotional text (170 characters max)

```
See appointments, results, medicines, and bills from Ibom Multi-Specialty Hospital. Request emergency help with your location when you need the hospital.
```

### Description

```
IMSH Patient is the patient app for Ibom Multi-Specialty Hospital in Ekit Itam, Uyo.

Use it after the hospital has registered you. You activate the account with your phone number and date of birth, then set a password.

What you can do
• See upcoming appointments and booking details
• Read laboratory and radiology reports the hospital has released
• Follow prescribed medicines and dose reminders
• Check bills and payment history
• See a scheduled operation
• Carry a digital hospital card
• Open linked family records when the hospital has set that up
• Send feedback or a complaint
• Request emergency help and share your location, plus an optional voice or video note

Emergency
If life or health is at immediate risk, call local emergency services or go to the nearest emergency department. The in-app request does not guarantee an ambulance or a response time. IMSH emergency is open 24 hours.

Privacy
Ibom Multi-Specialty Hospital is responsible for your records. Read the privacy policy at https://www.imsh.ng/privacy. You can delete your portal login in the app under Profile. Hospital clinical records stay with the facility as the law requires.

This app is for registered IMSH patients. A first visit still begins at the hospital.
```

### Keywords (100 characters max, comma-separated, no spaces after commas)

```
IMSH,hospital,patient,records,appointments,lab,results,medicines,Uyo,Akwa Ibom,clinic
```

### What’s New

```
First App Store release of IMSH Patient. Sign in to see appointments, results, medicines, bills, and hospital updates.
```

### Copyright

```
© 2026 Ibom Multi-Specialty Hospital
```

---

## Age rating / content

Answer the questionnaire honestly:

- Medical / treatment information: **Yes** (patient records, results, medicines)
- Unrestricted web access: **No**
- User-generated content: **Yes, limited** (feedback, complaints, emergency notes). There is no public feed.
- Messaging / chat with other users: **No** (patient app)
- Gambling, contests, unrestricted web: **No**

Expected rating: **12+** or **17+** depending on how Apple classifies medical/treatment info. Do not claim the app is for children.

---

## App Privacy (nutrition labels)

Tracking: **No**

Data used to track you: **None**

Collect, linked to identity, used for **App Functionality** only (not advertising, not analytics):

| Apple type | Collected | Linked | Tracking | Purpose |
|---|---|---|---|---|
| Name | Yes | Yes | No | App Functionality |
| Email Address | Yes | Yes | No | App Functionality |
| Phone Number | Yes | Yes | No | App Functionality |
| Physical Address | Yes | Yes | No | App Functionality |
| User ID | Yes | Yes | No | App Functionality |
| Device ID | Yes | Yes | No | App Functionality |
| Health | Yes | Yes | No | App Functionality |
| Precise Location | Yes | Yes | No | App Functionality |
| Photos or Videos | Yes | Yes | No | App Functionality |
| Audio Data | Yes | Yes | No | App Functionality |
| Other User Content | Yes | Yes | No | App Functionality |
| Other Diagnostic Data | Optional | No | No | App Functionality |

Do **not** tick Advertising, Analytics, Product Personalization, or Developer’s Advertising or Marketing.

Third-party processors to mention in the privacy policy (already written): Google Firebase Cloud Messaging, hosting/CDN, email/SMS providers used by the hospital.

Health data is **not** used for marketing.

---

## Review notes (paste into App Review Information)

```
IMSH Patient is the official patient portal for Ibom Multi-Specialty Hospital (IMSH), Ekit Itam II, Uyo, Akwa Ibom, Nigeria.

The app is submitted by [LEGAL ENTITY / APPLE TEAM NAME] on behalf of the hospital.
Authorization letter: [ATTACH HOSPITAL LETTER IF THE APPLE ACCOUNT IS NOT THE HOSPITAL]

HOW TO SIGN IN
This is not a public signup app. The hospital registers the patient first.

Demo account (already activated; this patient ID skips extra device approval):
• Phone: [REVIEW_PHONE]
• Password: [REVIEW_PASSWORD]
• Patient ID: Q4CMEZM8

Please keep the demo account signed in for the whole review. If a new phone asks for a verification code, that code is issued by hospital front desk / medical records, not by an automated SMS in every case.

WHAT TO TEST
1. Sign in with the demo phone and password.
2. Open Home, Appointments, Records / results, Medications, Billing, Health card.
3. Profile → Privacy policy and Terms of use (https://www.imsh.ng/privacy and https://www.imsh.ng/terms).
4. Profile → Delete portal account. This removes the app login only. Clinical records stay with the hospital. Please do not delete the shared demo account unless you are finished; we can restore it.
5. Emergency: from the login screen a guest can send a request. The screen tells the user to call emergency services if life is at risk. A request does not guarantee an ambulance.

PERMISSIONS
• Location, camera, microphone, photos: used for profile photo and emergency requests.
• Face ID: optional unlock, stays on device.
• Notifications: appointment, medication, and hospital alerts.

PAYMENTS
Hospital bills are for real-world medical services. The app shows balances. Online card payment is not offered in this version. Patients pay at the hospital billing desk.

CONTACT
Hospital: Ibom Multi-Specialty Hospital
Phone: (+234) 802-5001-790
Email: ibomspecialisthospitaluyo@gmail.com
Review contact: [YOUR NAME, PHONE, EMAIL]
```

---

## Screenshots

iPhone only (the Xcode project is iPhone-only).

Required sizes (use the current App Store Connect list for 6.7" / 6.5" / 5.5" as Apple requests):

1. Login
2. Home
3. Appointments
4. Lab / records
5. Medications
6. Billing
7. Health card
8. Emergency request (with the safety disclaimer visible)

Do not show real patient data. Use the demo account.

---

## Export compliance

`ITSAppUsesNonExemptEncryption` is `false`. The app uses HTTPS only.

In App Store Connect: **No**, the app does not use non-exempt encryption.

---

## Sign in with Apple

Not required. The app uses hospital phone + password only. There is no Google / Facebook login.

---

## Account deletion

Profile → Delete portal account.

Backend: `DELETE /patient-auth/account`

This must be deployed on `https://api.imsh.ng` before review.

---

## Push notifications (must work on the review build)

The iOS app is wired for FCM + APNs:

- Bundle ID `com.jointhevessel.imsh-patients`
- Firebase project `pantri-91766`
- Push entitlement + `remote-notification` background mode
- App requests notification permission after sign-in and uploads the FCM token

Before review, confirm all of these:

1. Apple Developer → Identifiers → `com.jointhevessel.imsh-patients` → Push Notifications enabled.
2. Firebase Console → Project settings → Cloud Messaging → Apple app configuration → **APNs Authentication Key** uploaded (the `.p8` you created). Use the same Team ID as the Xcode signing team (`UC628K57V5` unless you moved the app).
3. Production API has Firebase Admin credentials for **the same project** (`pantri-91766`). Coolify must set `FIREBASE_SERVICE_ACCOUNT_JSON` (or mount the JSON file). The Docker image does **not** include `firebase-service-account.json`.
4. After deploy, API logs should show `Firebase Admin initialized for FCM`. If you see `Firebase service account is not configured`, pushes will be skipped.
5. On a physical iPhone (not a simulator): install the TestFlight / review build, sign in, allow notifications, then trigger a test alert (device approval, appointment, or staff custom push). The lock screen should show the alert.

Simulator cannot receive real APNs.

---

## Guideline 5.1.1(ix) — healthcare apps

Apple expects a healthcare app to come from the provider or an authorized party. If the Apple Developer account is Vessel / an individual, attach a hospital authorization letter and put the hospital contact in Review Notes.

---

## Checklist before Submit for Review

- [ ] `www.imsh.ng` privacy and terms URLs open in a browser
- [ ] Optional: add DNS for apex `imsh.ng` if you want those URLs too
- [ ] `api.imsh.ng` healthy (`/health` and `/server-time`)
- [ ] Account deletion endpoint live
- [ ] Firebase Admin credentials on the production API
- [ ] APNs key in Firebase for this bundle ID
- [ ] Demo phone + password filled in Review Notes
- [ ] Hospital authorization letter attached if needed
- [ ] Privacy questionnaire matches the table above
- [ ] iPhone screenshots uploaded
- [ ] Built on a Mac with current Xcode (`pod install`, archive, TestFlight)
```
