# Glossit: Locked Brand Identity & Launch Spec

> **Status:** Locked & Implemented by **Rio** and **Aqeelah**. Deployed live on Firebase Hosting (`https://abe-beauty-sa-6cc5a.web.app`).

---

## 1. Locked Brand Decisions
- **Brand Name:** **Glossit**
- **Launch Cities:** Cape Town (CPT) and Johannesburg (JHB)
- **Category Scope:** Launching with Nails, built to expand into Wigs/Hair and Lashes/Brows without rebranding.
- **Primary Wordmark:** Full **Brush Cursive `Glossit`** (`Alex Brush`, Deep Espresso `#2B2123`) on **Soft Blush (`#F5E6E8`)**, paired with tracked uppercase `Plus Jakarta Sans` sub-captions in Warm Champagne (`#B89278`).
- **App Icon (iOS Squircle & Android Adaptive):** **Icon 01: Full Brush Cursive `Glossit` Wordmark** centred cleanly on a matte **Soft Blush satin tile** (`#F8ECEE` to `#EED7DB`), zero outer rings or sparkles.
- **Animated Splash Screen:** **Right-Handed Phone-Grip 5-Shade Manicure Splash**
  - Four normal-proportioned fingers wrap in from the left edge; thumb wraps in from the right edge.
  - Pixel-accurate Warm Champagne & Deep Espresso brush sweeps across all five sculpted almond nails in sequence, painting the **5-Shade Warm Luxury Tonal Manicure**:
    1. Index: Warm Champagne (`#C79F85`)
    2. Middle: Signature Dusty Rose (`#C87D87`)
    3. Ring: Deep Berry Rose (`#99515C`)
    4. Pinky: Deep Espresso Noir (`#36292C`)
    5. Thumb: Soft Blush Milk (`#EABFC6`)
  - Reveals the statement **Brush Cursive `G`** framed between the gripping fingers, followed by the **Brush Cursive `Glossit`** wordmark and `VERIFIED BEAUTY STUDIOS` below.

---

## 2. Core Palette & Typography Tokens
| Role | Token | Hex |
| :--- | :--- | :--- |
| Primary Canvas | Alabaster Cream | `#FAF6F5` |
| Brand Surface & App Icon Base | Soft Blush | `#F5E6E8` |
| Pure Surface Card | Pure White | `#FFFFFF` |
| Primary Brand Accent | Dusty Rose | `#C87D87` |
| Hover / Active Accent | Deep Rose | `#A65E68` |
| Metallic Accent | Warm Champagne | `#B89278` |
| Primary Text & Wordmark Ink | Deep Espresso Charcoal | `#2B2123` |
| Muted Body Text | Muted Espresso | `#6E5A5D` |
| Border Hairline | Warm Border | `#EADCD9` |
| Success | Sage | `#5E8C76` |

- **Brand Signature / Wordmark & Splash `G`:** *Alex Brush* (Brush Cursive, bundled at `abe_app/assets/fonts/AlexBrush-Regular.ttf`). **Strict Usage Rule:** Use *Alex Brush* strictly where `Glossit` acts as the logo (App Icon, Splash Screen, Welcome/Sign-In hero wordmark, and Explore Feed top-left AppBar at 32px+). Keep all other UI headings, prices, buttons, and inline body text (`Glossit Wallet`, `Glossit Chairs`, etc.) in *Cormorant Garamond* and *Plus Jakarta Sans*.
- **Editorial Headings:** *Cormorant Garamond* (SemiBold / Bold)
- **UI Body, Prices, Badges & Controls:** *Plus Jakarta Sans*

---

## 3. Interactive Prototypes & Production Assets
- Final Logo & App Icon Board: [glossit_brand_board.html](glossit_brand_board.html)
- Interactive Holding-the-Phone Splash Demo: [glossit_splash_demo.html](glossit_splash_demo.html)
- App Icon Masters (1024x1024): [glossit_app_icon_1024.png](assets/glossit_app_icon_1024.png) and [glossit_app_icon_1024.svg](assets/glossit_app_icon_1024.svg)
- Wordmark SVG Masters: [glossit_wordmark_blush.svg](assets/glossit_wordmark_blush.svg) and [glossit_wordmark_dark.svg](assets/glossit_wordmark_dark.svg)
- Flutter Animated Splash Screen: `abe_app/lib/shared/widgets/glossit_splash_screen.dart`

---

## 4. Implementation Status (Completed)
- [x] Exported production **Icon 01** PNGs (`1024x1024` master, Web favicon & PWA icons, 5 Android `mipmap-*` launchers, and 19 iOS `AppIcon.appiconset` assets).
- [x] Bundled `AlexBrush-Regular.ttf` in `abe_app/pubspec.yaml` and implemented `GlossitSplashScreen` (right-handed 5-shade tonal manicure with 1:1 brush tracking) wired into `abe_app/lib/main.dart`.
- [x] Applied Brush Cursive `Glossit` logo wordmark to the Splash Screen, Welcome/Sign-In header, and Explore Feed AppBar.
- [x] Rebranded `abe_app/`, `public-site/`, `founder-hub/`, `functions/`, and root docs from ABE to **Glossit**, verified all tests, and deployed live on Firebase Hosting (`https://abe-beauty-sa-6cc5a.web.app`).

---

## 5. Phase D Seasonal Themes (Post-Launch Admin Presets)
*(Extracted from archived `docs/archive/chats/CHAT_BRAND_STUDIO.md` for post-launch implementation)*

- **Admin-Toggleable Presets (No App Store Release Required):** Once core launch stabilises in Phase D / v1.1+, define a `SeasonalThemePreset` config in `abe_app/lib/core/config/brand_config.dart` and `feature_flags.dart` (toggled via Remote Config / Admin Console):
  - **February (Valentine's & Galentine's):** *Velvet Rose & Ruby Chrome* accent preset + bestie promos.
  - **August (SA Women's Month):** *Champagne Gold & Soft Lilac/Blush* preset + SA Nail Artist spotlights.
  - **October (Spooky Glam):** *Midnight Plum, Espresso & Burnt Copper* dark-luxury editorial accents (never bright orange/black).
  - **December (Festive & CPT/JHB Summer):** *Sunlit Champagne, Coral Blush & Shimmer* preset + holiday booking tags.
  - **April / Heritage / Spring:** Optional subtle badge and banner swaps.
