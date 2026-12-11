---
name: abe-anti-ai-design
description: >-
  Enforces the Glossit Warm Luxury Design System and anti-AI copywriting rules
  across Flutter (abe_app/lib/) and Web (public-site/, founder-hub/, Web Admin).
  Activate whenever building, polishing, or reviewing UI components, screens,
  themes, Responsive Admin workspaces, or user-facing copy.
---

# Glossit Anti-AI Design & Copywriting Skill

Use this skill alongside `ui-ux-pro-max`, `design-system`, and `ui-styling` whenever creating or modifying any UI screen, widget, or user-facing string in **Glossit**.

---

## 1. What Is Strictly Forbidden ("Anti-AI Slop" Rules)
1. **No Default Material/AI Templates:** Never use default Flutter Material purple/blue palettes, generic floating action buttons, or unstyled `Card` widgets.
2. **No Em-Dashes:** Never output the `\u2014` character anywhere in UI text, placeholders, error messages, or comments.
3. **UK / South African English Only:** Always use British/South African spelling (*colour, centre, organise, programme, cancelled, randomised, tokenisation, Rands / R*).
4. **No Legacy `"Visual Contract"` or `@abe.co.za` Strings in User-Facing UI:** Use *"booked nail look"* or *"look listing"* in client/tech/admin UI copy, `@glossit.co.za` emails, and remove any `"Spark-plan mode"` or mojibake (`â€¢` -> `•`).
5. **No AI Buzzwords:** Never write phrases like *seamless experience, elevate your beauty, delve, testament, game-changer, empower*. Write warm, clear, direct human copy.

---

## 2. Official Glossit Colour Palette ("Warm Luxury Beauty Studio")
Configure these exact tokens in `BrandConfig` / `AbeTheme` and Web CSS:
- `bgCream` (`#FAF6F5`): Primary app scaffold background (warm alabaster cream, never stark `#FFFFFF` or cold grey `#F5F5F5`).
- `surfaceCard` (`#FFFFFF`): Elevated cards, inspector panels, and sheets.
- `blushSoft` (`#F5E6E8`): Highlight backgrounds, active selection pills, and soft badges.
- `rosePrimary` (`#C87D87`): Primary CTA buttons, active toggles, and progress fills.
- `roseDark` (`#A65E68`): Pressed states, high-contrast badge text, and links.
- `champagne` (`#B89278`): Secondary accents, Certified Pro seal borders, and Salon Partner tags.
- `espresso` (`#2B2123`): Primary typography and dark contrast pills (never harsh `#000000`).
- `textMuted` (`#6E5A5D`): Subtitles, durations, and secondary metadata.
- `borderWarm` (`#EADCD9`): 1px hairline card borders and dividers.
- `sageSuccess` (`#5E8C76`): Verified badges, PIN confirmation, and completed states.
- `errorTerracotta` (`#B85450`): Policy warnings and alerts.

---

## 3. Typography & Hierarchy
- **Brand Signature (`Alex Brush`):** Use strictly where `Glossit` acts as the logo (App Icon, Splash Screen, Welcome/Sign-In wordmark, Explore AppBar, Admin Studio rail header).
- **Editorial Headings (`Cormorant Garamond`):** Semi-bold (`w600`) or Bold (`w700`), tight letter-spacing (`-0.01em`), used for screen titles, salon names, and section headers.
- **Body, Prices & Controls (`Plus Jakarta Sans`):**
  - Prices (`R450`, minimum `R250` floor) and Durations (`90 mins`) must be bold (`w700`), use `FontFeature.tabularFigures()`, and remain scannable on every look card.
  - Buttons and badges use `w600` or `w700` with pill-shaped radii (`999px`) or soft rounded corners (`14px` to `22px`).

---

## 4. Signature Glossit UI Components
1. **Booked Nail Look Card:**
   - Aspect ratio `4:5` or `3:4` crisp natural-light nail photography (`DiscoveryFeedSkeletonGrid` shimmer during async loading).
   - Top-left overlay pill: Artist Tier Badge (*Rising Artist*, *Verified Artist*, or *Certified Pro*).
   - Bottom glass/cream bar stamped cleanly onto the card: **Exact Base Price (`R350`)** + **Exact Duration (`90 mins`)** + **Verified Studio Area (`CPT` / `JHB`)**.
2. **Dynamic Modifier Switches (NotebookLM-Verified Defaults):**
   - Tactile toggle rows (*Own Soak-Off / Removal (+R80 • +25 mins)*, *Foreign Soak-Off (+R140 • +40 mins)*, *Extra Length (+R120 • +40 mins)*, *Single Nail Repair (+R45 • +15 mins)*, *Accent Art (+R40 • +15 mins)*, *Full-Set French / Chrome (+R100 • +30 mins)*) that update the sticky total bar immediately.
3. **Responsive Admin Studio (`MasterAdminCommandCentreScreen`):**
   - Desktop (`>= 1024px`) `NavigationRail` + Master-Detail Split (`55% / 45%`) `#FFFFFF` Inspector Drawer; Tablet compact rail; Mobile 4-item `NavigationBar`. Zero cramped multi-field `AlertDialog` forms.
