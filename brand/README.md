# Glossit Brand Identity & Assets

This folder is the single source of truth for the **Glossit** visual identity, locked by **Rio** and **Aqeelah** for our Cape Town and Johannesburg launch.

## Folder Contents
- **[BRAND_GUIDELINES.md](BRAND_GUIDELINES.md):** Locked brand specification, Warm Luxury colour tokens, typography rules, Icon 01 app icon spec, 5-shade tonal manicure palette, and splash screen choreography.
- **[glossit_brand_board.html](glossit_brand_board.html):** Interactive Soft Blush logo & app icon comparison board (double-click to open in any browser).
- **[glossit_splash_demo.html](glossit_splash_demo.html):** Interactive right-handed holding-the-phone 5-shade manicure splash screen prototype (double-click to replay, toggle 0.5x slow-mo, or test typography).
- **Production Vector Masters (`assets/`):**
  - [glossit_app_icon_1024.svg](assets/glossit_app_icon_1024.svg): 1024x1024 iOS/Android app icon master (**Icon 01**: Brush Cursive `Glossit` on Soft Blush Satin).
  - [glossit_wordmark_blush.svg](assets/glossit_wordmark_blush.svg): Primary Soft Blush Surface wordmark lockup.
  - [glossit_wordmark_dark.svg](assets/glossit_wordmark_dark.svg): Deep Espresso dark / salon window decal wordmark lockup.
- **Flutter Implementation:**
  - `../abe_app/lib/shared/widgets/glossit_splash_screen.dart`: Production animated Flutter splash screen widget.
  - `../abe_app/test/glossit_splash_screen_test.dart`: Widget tests verifying animation lifecycle and reduced-motion accessibility.
- **Archive (`explorations/`):** Early AI-generated hand-and-brush explorations kept for reference.
