# 🔥 HabitTracker

A habit tracker for iPhone that turns “I’ll start Monday” into a streak you don’t want to break. Check things off in the app, or straight from your Home Screen.

**📱 iOS 17+ · 🛠️ SwiftUI · 📄 MIT**

| Today | Habits | Stats | Widgets |
|:---:|:---:|:---:|:---:|
| <img src="docs/screenshots/today.png" width="200" alt="Today screen"> | <img src="docs/screenshots/habits.png" width="200" alt="Habits list"> | <img src="docs/screenshots/stats.png" width="200" alt="Stats screen"> | <img src="docs/screenshots/widgets.png" width="200" alt="Home Screen widgets"> |

> **Vibe-coded.** I built this by chatting with an AI (Claude) and steering by feel.

---

## ✨ Features

### ☀️ Today
- Habits grouped into **Morning**, **Afternoon** and **Evening**
- A progress ring, daily score and 7-day strip
- **All / To do / Done** filters

### ✅ Habits
- Simple check-offs, or counted goals like **8 times a day**
- Daily or on chosen days (Mon, Wed, Fri…)
- Categories such as Focus, Health and Fitness

### 🔥 Streaks
- Keep the flame alive day after day
- ❄️ Streak freezes and skipped days, because life happens

### 📊 Stats
- **7, 30 and 90 day** views
- Consistency, check-ins, best streak and record
- Insights that point out your strongest and weakest days

### 🧩 Widgets
| Widget | What you get |
|---|---|
| Month | One habit’s month at a glance, with one-tap check-off |
| Year | A full-year heatmap |
| Today | Your list for the day, checkable from the Home Screen |
| Lock Screen | Today’s progress without unlocking |

---

## 📲 Install it on your iPhone

HabitTracker isn’t on the App Store, so you install it with Xcode. It’s free.

**You need:** a Mac with Xcode, an iPhone on iOS 17 or later, a cable and an Apple ID.

1. **Get the code**
   ```bash
   git clone https://github.com/klooolop/HabitTracker.git
   cd HabitTracker
   open HabitTracker.xcodeproj
   ```
2. **Sign in:** in Xcode, open **Settings → Accounts** and add your Apple ID.
3. **Make it yours:** press `⇧⌘F`, search for `com.louay` and replace it with something unique, like `com.yourname`.
4. **Sign both targets:** for **HabitTracker** and **HabitWidget**, open **Signing & Capabilities**, pick your team and check that both use the same App Group.
5. **Connect your iPhone** and tap **Trust** when asked.
6. **Turn on Developer Mode:** on the iPhone, go to **Settings → Privacy & Security → Developer Mode**, then restart.
7. **Run:** choose your iPhone at the top of Xcode and press **▶**.
8. **If iOS says “Untrusted Developer”:** go to **Settings → General → VPN & Device Management**, trust your Apple ID, then open the app.

> ⏳ With a free Apple ID the app stops opening after **7 days**. Plug in and press ▶ again. Don’t delete the app first, or you’ll lose your habits.

### Add a widget
1. Touch and hold your Home Screen, then tap **Edit → Add Widget**.
2. Search for **Habits** and pick a size.
3. To choose which habit a calendar widget shows, touch and hold it, tap **Edit Widget** and type the habit’s name.

---

## 🗺️ Roadmap

- 🤖 No Android version yet. Maybe in the future.

## 🤝 Contributing

Found a bug or have an idea? Open an issue or a pull request.

## 📄 License

Released under the [MIT License](LICENSE).
