# Glossit: Certified Pro Quality Checklist & Standard Add-On Modifiers

> **Document Purpose:** Vetting standard for onboarding Founding Nail Artists and awarding the **Certified Pro** badge in Cape Town (CPT) and Johannesburg (JHB), plus standard add-on modifier pricing and time rules.
> **Owners:** Aqeelah (Head of Quality & CPT Operations) and Rio (Engineering & JHB Operations).
> **Status:** EGM-reviewed (`egm-style`, `egm-comprehension`, `egm-design`).

---

## 1. The 6 Non-Negotiable "Certified Pro" Quality Standards

Every nail artist applying for Founding Artist onboarding or the **Certified Pro** badge submits **5 recent, unedited, natural-light photos** of completed nail sets (no heavy skin-blur filters or stock inspiration photos).

**Scoring Rule:** Each of the 5 sets is scored out of 12 points (2 points per standard). To pass, an artist must achieve a **minimum 10/12 average across all 5 sets**, with **zero automatic fails on any individual set**. Artists who score below 10/12 receive specific written feedback and may re-submit 5 new sets after 14 days.

| # | Standard | What Passes (2 pts) | Automatic Fail (0 pts) |
| :--- | :--- | :--- | :--- |
| 1 | **Cuticle Neatness & Skin Safety** | Clean, dry-prep cuticle line with zero gel flooded onto the skin or sidewalls. No redness, cuts, or torn eponychium (living skin at the nail base). | Product touching skin (high allergy/lifting risk) or visibly nicked/bleeding cuticles. |
| 2 | **Apex & Structural Balance** | Correct apex placement for the nail length, even C-curve, and smooth side profile with no flat stress points or bulky tips. | Bulky, uneven, or flat extensions prone to snapping at the stress zone. |
| 3 | **Shaping Consistency Across All 10 Nails** | Uniform length and symmetry across matched fingers (left vs right hand) with crisp, intentional sidewalls (almond, coffin, square, oval). | Mismatched lengths, crooked tips, or lumpy free edges. |
| 4 | **Surface Finish & Art Precision** | Smooth light line (clean reflection with no dips or dust bumps), crisp French/art lines, and sealed free edges. | Bubbles, dust trapped in top coat, patchy colour, or unsealed tips. |
| 5 | **Hygiene & Commercial Venue Verification** | Passes 3-point commercial venue check (Google Maps commercial pin + storefront/signage photo + owner/lease confirmation) OR books into a verified Glossit Partner Salon chair. Sanitised metal implements (autoclave or hospital-grade disinfectant) and fresh single-use files per client. | Working from a residential bedroom, flat, or house call (strictly banned on Glossit, even with a separate home entrance unless commercially zoned) or visibly unhygienic workstation. |
| 6 | **Photo Honesty & Retention Proof** | Natural lighting, sharp focus, zero heavy filters hiding cuticle work, plus realistic wear/retention (3+ weeks on BIAB [builder gel], soft gel, or acrylic without premature lifting). | Heavily filtered/stock photos, stolen Pinterest inspiration passed off as own work, or repeated lifting complaints. |

### Tier Progression & Badge Rules
- **Rising Artist:** Newly approved artist with a verified commercial venue and a clean onboarding portfolio.
- **Verified Artist:** Unlocked after **10+ completed bookings**, a **4.7+ star average rating**, and a **spot-audit of live in-app completion photos** (confirming photo quality and no dummy captures).
- **Certified Pro:** Awarded via Aqeelah's quality audition against the 6 standards above (Founding Artists who pass the audition receive **Certified Pro** immediately).

### Host Salon vs Visiting Artist Kit Split (Partner Salon Bookings)
- **Host Salon provides:** Nail desk, client & artist chairs, power outlet, bin, and desk surface sanitiser.
- **Visiting Artist brings:** Personal sterilised metal implements, single-use files/buffers, UV/LED lamp, e-file/dust collector, and all gels/acrylics/consumables.

---

## 2. Standard Add-On Modifiers (Market-Backed Baseline: CPT & JHB)

Based on current Cape Town and Johannesburg independent studio pricing (BIAB / structured gel overlays average **R350 to R520**; refills **R300 to R420**), every nail look on Glossit carries a **fixed base price (ZAR)** and **exact base duration (minutes)**, plus optional client toggles that update total price and appointment length at checkout:

| Add-On Toggle | Recommended ZAR Range | Default Time Added | Policy Note |
| :--- | :--- | :--- | :--- |
| **Soak-Off / Removal (Own Work)** | R50 to R100 (Default: R75 to R80) | +25 mins | Safe acetone or gentle e-file removal before new set. |
| **Soak-Off / Removal (Foreign Set)** | R100 to R180 (Default: R140) | +40 to +45 mins | Extra buffer for unknown acrylic or hard gel from another salon. |
| **Extra Length (Long / XL Extensions)** | R80 to R200 (Default: R120) | +40 mins | Covers additional tip/form shaping and structural product. |
| **Nail Repair (Per Broken Nail)** | R30 to R65 per nail (Default: R45) | +15 mins per nail | Silk wrap, BIAB rebuild, or single tip replacement. |
| **Accent Art (1 to 2 Nails)** | R20 to R70 (Default: R40 to R45) | +15 mins | Split out from full-set art; only for plain/solid base looks. |
| **Full-Set French / Chrome / Ombre** | R70 to R180 (Default: R100 to R110) | +30 to +35 mins | Only available as an add-on on plain/solid base looks (never added on top of a photo that already shows art). |

### Golden Pricing Rule & Pre-PIN Condition Check
- **Global Floor & Chair-Fee Guard:** All catalogue looks must meet the **R250 minimum price floor**, and Partner Salon bookings enforce `Chair Fee <= 35% of Look Price` (preserving at least 50% net artist take-home after the 15% platform fee).
- **Code Sync Note:** Standard add-on prices and durations above are mirrored directly in `abe_app/lib/features/booking/domain/models/booking_modifier.dart` (`BookingModifier.standardPresets()`).
- **Zero surprise fees:** Anything shown in the look photo **must** be included in the base price and exact base duration. Clients are never charged hidden "art fees" or "top-coat fees" at the chair.
- **Pre-PIN Condition Check SOP:** If a client arrives with undisclosed broken nails or thick foreign acrylic that was not toggled at checkout, the artist requests an in-app add-on adjustment (which the client approves in-app) **before** entering the 4-digit PIN. Off-platform cash or EFT top-ups are not permitted.
