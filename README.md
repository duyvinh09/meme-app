# 📸 Meme — AI-Powered Social Expense Management for Gen Z

<p align="center">
  <img src="assets/icons/meme_wordmark.png" alt="Meme Logo" width="220" onerror="this.style.display='none'"/>
</p>

<p align="center">
  <b>"Every expense tells a story."</b><br/>
  Track expenses, manage group funds, and share moments with AI-powered tools.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Version-2.0.0-blue.svg?style=for-the-badge&logo=semver&logoColor=white" alt="Version 2.0.0"/>
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter"/>
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart"/>
  <img src="https://img.shields.io/badge/Firebase-FFCA28?style=for-the-badge&logo=firebase&logoColor=black" alt="Firebase"/>
  <img src="https://img.shields.io/badge/Cloud_Firestore-FFA000?style=for-the-badge&logo=firebase&logoColor=white" alt="Firestore"/>
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20iOS-brightgreen?style=for-the-badge" alt="Platforms"/>
</p>

<p align="center"><strong>English</strong> · <a href="./README.vi.md">Tiếng Việt</a></p>

---

## 🌟 Project Overview

**Meme** helps Gen Z manage personal expenses and group funds with AI-assisted receipt scanning, category suggestions, and caption generation. Save income and expenses with a photo, short video, caption, or location. Keep moments private or share them with friends and group members.

### 🤝 Project Credits

**Đinh Duy Vinh** created Meme and leads its development. [GitHub](https://github.com/duyvinh09/)

- **Trần Nguyễn Quốc Huy** developed AI receipt scanning to prefill the total and select a category. [GitHub](https://github.com/QHuy1202)
- **Lê Anh Nam** developed AI caption generation. [GitHub](https://github.com/NamLe1808)
- **Phạm Ngọc Vũ** developed AI category selection from photos. [GitHub](https://github.com/Ngocvu2604)

---

## 🚀 Implemented Features

> 📖 Read the detailed feature guide in [APP_FEATURES.md](./APP_FEATURES.md).

### 📸 1. Photo & Video Capture

- **Square camera.** Capture with the front or rear camera. Front-camera photos and videos match the mirrored preview.
- **Short videos.** Record clips up to 5 seconds, with audio controls and automatic thumbnails.
- **Photobooth.** Choose a template with one to four slots, take photos in sequence, and review the finished collage before posting.
- **Receipt scanning.** Scan the receipt inside the square camera frame. On-device OCR reads Vietnamese and English receipts and can prefill the total and suggest a category for review.
- **Smart category suggestions.** The preview suggests a category from photos. For Photobooth, it analyzes the captured photos independently of the decorative frame.
- **Gen Z captions.** Generate short, playful captions. Meme follows the language of your draft and uses the app language when the caption field is blank.
- **Voice entry.** Extract the amount, category, and transaction type from Vietnamese or English phrases such as *“ăn bún bò 35k”* or *“spent 50 on gas”*.
- **GPS check-ins.** Attach a location to a transaction and look up its place name.

### 👥 2. Social Finance & Group Funds

- **Privacy controls.** New posts are private by default. Choose to share with friends, close friends, or a group when posting.
- **Group funds.** Track the shared balance, add contributions, record group expenses, and review who contributed.
- **Moments feed.** View friends’ posts, react with emoji, reply, and mention friends. A post still uploading appears in the feed with its media preview and sending status.
- **Direct and group chat.** Send messages and view photos and videos, with customizable chat bubbles.
- **Nearby places.** Group chat can suggest places based on the remaining fund balance, using dataset price estimates where available. Open directions or call a place when contact details are available.

### 📅 3. Threaded Polaroid Calendar

- **Threaded monthly grid.** Daily photo tiles are connected by a dashed thread.
- **Income and expense colors.** Green outlines mark income and red outlines mark expenses.
- **Milestones.** The calendar highlights the account creation date or the date of the first Meme.
- **Day details and timeline.** Browse all transactions for a day. Group expenses carry a compact badge on the transaction image.

### 📊 4. Analytics & Spending Maps

- **Interactive charts.** Review income and expenses by day, week, month, or year. The category chart labels up to six slices that each represent at least 1.5% of the total. Tap a slice to inspect its details.
- **Personal spending map.** See where recorded expenses took place using location pins and clusters.
- **Group spending map.** Replay geotagged expenses directly in the group details screen, with category markers and a running total. Choose a month, a year, or all time.
- **Budgets.** Set weekly, monthly, or yearly limits, with recurring periods and alerts when spending exceeds the limit.

### 🎮 5. Gamification & Personalization

- **Spending streaks.** Log transactions on consecutive days to unlock badges and profile frames.
- **Daily Moments.** See greetings and messages based on the time of day and today’s spending.
- **Meme Rewind.** Look back on monthly and yearly spending in an animated story.
- **Android home-screen widgets.** View your calendar, moments, or spending stats. The 4×2 and 4×4 stats widgets show the date and schedule a refresh at local midnight.
- **Language and currency.** Use Meme in Vietnamese or English with VND or USD formatting.
- **Development team.** The About page in the Profile tab lists contributors and links to the project’s GitHub repository and releases.

---

## 🔮 Roadmap

- [x] 🤖 **Photo-based category suggestions** in the transaction preview.
- [x] 🧾 **Receipt OCR** for suggesting an amount and category from a camera capture.
- [x] ✨ **Smart captions** in Vietnamese and English.
- [ ] 🧠 **AI financial advisor and spending roast** with spending insights and playful over-budget feedback.
- [ ] 🎙️ **Conversational finance assistant** for questions about spending and remaining budgets.
- [ ] 🧩 **Interactive widgets** with more actions on Android and support for iOS.

---

## 🛠️ Tech Stack & Architecture

### Frontend

- **App framework** · [Flutter](https://flutter.dev/) and Dart, with `Provider` for state management.
- **Navigation** · Named routes and modal bottom sheets.
- **Rendering** · `CustomPainter`, `fl_chart`, `google_maps_flutter`, and `cached_network_image`.
- **Capture and media** · `camera`, `image`, `video_player`, and `video_thumbnail`.
- **On-device recognition** · Google ML Kit for receipt text and TensorFlow Lite for image category suggestions.
- **Android widgets** · `home_widget` and native Android widget providers.

### Backend & Cloud Services

- **Accounts and data** · Firebase Authentication and Cloud Firestore.
- **Transaction media** · Locket upload service with Cloudinary fallback.
- **Notifications** · Firebase Cloud Messaging and `flutter_local_notifications`.

---

## 📂 Project Structure

```text
lib/
├── core/
│   ├── constants/       # Design tokens and streak milestones
│   ├── extensions/      # Localization and date helpers
│   ├── routes/          # Route names and route generation
│   ├── services/        # Speech, location, and shared services
│   ├── theme/           # App and camera themes
│   └── utils/           # Currency and input formatting
├── data/
│   ├── datasources/     # Remote and local data sources
│   ├── models/          # Transactions, users, budgets, and groups
│   └── repositories/   # Data access and persistence
├── features/
│   ├── auth/            # Sign-in, registration, and password reset
│   ├── budget/          # Budget limits and periods
│   ├── capture/         # Camera, Photobooth, receipt scan, and preview
│   ├── chat/            # Direct and group messaging
│   ├── feed/            # Moments feed, reactions, and replies
│   ├── home/            # Dashboard, calendar, and Daily Moments
│   ├── profile/         # Profile, friends, group funds, and settings
│   ├── rewind/          # Monthly and yearly recaps
│   ├── splash/          # Startup screen
│   └── stats/           # Charts and spending maps
├── l10n/                # Vietnamese and English translations
└── main.dart            # App entry point
```

---

## 💻 Getting Started

### 1. Prerequisites

- Flutter **3.41.0+** with Dart **3.11.0+**, based on the checked-in dependency lockfile.
- Android Studio and the Android SDK for Android, or macOS with Xcode for iOS.
- A connected device or emulator. Use a physical device to test camera capture and receipt scanning.

### 2. Install and run

```bash
git clone https://github.com/duyvinh09/meme-app.git
cd meme-app
flutter pub get
flutter gen-l10n
flutter run
```

### Spending maps on Android

Copy [`.env.example.json`](./.env.example.json) to `.env.json` in the repository root and set `GOOGLE_MAPS_API_KEY`. Enable **Maps SDK for Android** and billing for the corresponding Google Cloud project. Restrict the key to the package `com.duyvinh09.memeapp` and the SHA-1 fingerprint of the certificate that signs your build. On Windows, run `.\gradlew.bat signingReport` in `android/` to find the debug fingerprint.

Rebuild the app with `flutter run --dart-define-from-file=.env.json` after changing the key so Gradle can update the Android manifest.

---

## 📄 License

Meme was built for learning, research, and personal product development.

*Built with ❤️ using Flutter and Firebase.*
