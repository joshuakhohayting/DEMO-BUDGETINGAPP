# Home Budget

<!-- TODO: One or two sentences on who the app is for and what problem it solves. -->
A senior-friendly iOS app for keeping household spending, bills, and home utility costs under control — with large, high-contrast screens that are easy to read and tap.

<!-- TODO: Add screenshots. Put images in a `docs/` folder and update the paths below. -->
<p align="center">
  <img src="docs/home.png" width="200" alt="Home screen" />
  <img src="docs/budget.png" width="200" alt="Budget screen" />
  <img src="docs/utilities.png" width="200" alt="Utilities screen" />
  <img src="docs/settings.png" width="200" alt="Settings screen" />
</p>

## Features

- **Home** — a dashboard of this month's spending, upcoming bills, and alerts.
- **Budget** — spending categories with monthly limits and progress bars, plus quick spending logging.
- **Utilities**
  - Local weather and a 5-day forecast for your ZIP code
  - Heat advisories and estimated daily cooling costs
  - Electric budget calculator: daily average, projected month total, over/under budget, daily allowance left, and the cost of running the AC today
- **Settings** — profile, income and pay schedule, and **Home & energy** (ZIP code, electric budget, AC power, price per kWh).
- **Accounts and sync** — sign in with Firebase Authentication; data is saved to Cloud Firestore so it follows you across devices.
- **Accessible design** — 52pt+ touch targets, large type, 4.5:1 minimum contrast, and VoiceOver labels.

## Tech Stack

| Area | Technology |
| --- | --- |
| UI | SwiftUI |
| Language | Swift (async/await) |
| Auth | Firebase Authentication |
| Database | Cloud Firestore |
| Weather | [Open-Meteo](https://open-meteo.com) (free, no API key) |
| Geocoding | Apple Core Location |

## Requirements

- Xcode 27 or later
- iOS 27.0 or later
- A Firebase project (see setup below)

## Getting Started

1. **Clone the repository**

   ```bash
   git clone https://github.com/joshuakhohayting/Budgeting-App.git
   ```

2. **Open the project in Xcode.** <!-- TODO: Update if the .xcodeproj lives somewhere else. -->
   Xcode resolves the Swift packages (Firebase) automatically on first open.

3. **Connect your own Firebase project**
   1. Create a project in the [Firebase console](https://console.firebase.google.com).
   2. Add an iOS app using the bundle identifier `com.joshuakhohayting.homebudget` (or your own).
   3. Download `GoogleService-Info.plist` and replace the one in this folder.
   4. Enable **Authentication** (Email/Password) and **Cloud Firestore**.
   5. Set Firestore security rules so each user can only read and write their own data (see below).

4. **Build and run** on a simulator or device (⌘R).

## Firestore Data Structure

Each user's data lives under their own document:

```
users/{uid}                      profile, preferences, Home & energy settings
├── categories/{categoryId}      budget categories and limits
├── transactions/{transactionId} logged spending
├── bills/{billId}               upcoming and paid bills
├── accounts/{accountId}         linked accounts
├── utilities/{utilityType}      utility providers and estimates
├── usage/{yyyy-MM-dd}           daily utility usage
├── monthlySummaries/{yyyy-MM}   monthly totals
└── alerts/{alertId}             alerts shown on Home
```

Suggested security rules:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{uid}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }
  }
}
```

## Project Structure

| File | Purpose |
| --- | --- |
| `MyApp.swift`, `RootView.swift`, `MainView.swift` | App entry, sign-in routing, and tab bar |
| `AuthView.swift`, `AuthManager.swift` | Sign in and account management |
| `OnboardingFlow.swift`, `OnboardingSteps.swift` | First-run setup |
| `HomeView.swift`, `BudgetView.swift`, `UtilitiesView.swift`, `SettingsView.swift` | Main screens |
| `EditSheets.swift` | Forms for adding and editing data |
| `UserProfile.swift`, `DataManager.swift` | App state |
| `FirestoreService.swift`, `FirestoreModels.swift` | Firestore reads, writes, and document models |
| `WeatherService.swift` | Geocoding and the Open-Meteo forecast |
| `Theme.swift`, `Components.swift`, `Money.swift` | Design system, shared UI, and currency helpers |

## Roadmap

<!-- TODO: Edit to match your plans. -->
- [ ] Bank account linking
- [ ] Bill and budget push notifications
- [ ] AI utility assistant
- [ ] Trusted contact sharing

## Contributing

<!-- TODO: Remove this section if the project is personal. -->
Pull requests are welcome. For larger changes, please open an issue first to discuss what you'd like to change.

## License

<!-- TODO: Choose a license (e.g. MIT) and add a LICENSE file, or state "All rights reserved". -->
This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.

## Acknowledgements

- Weather data by [Open-Meteo.com](https://open-meteo.com) (CC BY 4.0)
- Built with [Firebase](https://firebase.google.com)
