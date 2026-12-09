# insta_clone — Liquid Glass + Clay UI

## Setup (Termux / proot)

1. Apne existing `insta_clone` folder ka backup le lo (agar kuch important already hai):
```bash
cd ~
mv insta_clone insta_clone_old_backup
```

2. Ye zip extract karo apne `~` (home) me:
```bash
cd ~
unzip insta_clone.zip
cd insta_clone
```

3. Dependencies pull karo:
```bash
flutter pub get
```

4. Run karo (adb fix ke baad, ya web-server se bina adb ke):
```bash
# Agar adb kaam kar raha hai (android-tools install karne ke baad):
flutter run

# Agar adb issue hai, web preview:
flutter run -d web-server --web-port 8080
# fir browser me open karo: http://localhost:8080
```

## Project structure
```
lib/
  main.dart                   -> app entry point
  models/post.dart             -> Post + Story data models (dummy data included)
  widgets/clay_container.dart  -> reusable claymorphism container
  widgets/glass_container.dart -> reusable liquid glass (blur) container
  widgets/post_card.dart       -> feed post card (clay style)
  screens/feed_screen.dart     -> main feed with stories + glass app bar + clay bottom nav
```

## Design notes
- **Clay** = solid base layer: post cards, bottom nav, story avatar rings, buttons.
- **Glass** = floating overlay layer: app bar, modals/bottom sheets, overlays.
- Dummy images aa rahi hain `picsum.photos` se — real backend lagate waqt `models/post.dart` me
  dummy lists ko API data se replace karna.
- `GlassContainer` BackdropFilter use karta hai jo GPU-heavy hai — ise list items me mat use karo,
  sirf app bar / modals / story viewer jaise fixed overlays me use karo.

## Next steps (not included yet)
- Auth screens (login/signup) — clay style forms
- Story viewer (full-screen glass overlay with progress bars)
- Comments bottom sheet (glass)
- Real backend integration (Firebase / custom API)
