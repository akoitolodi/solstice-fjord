# Solstice Fjord — Visual & Interaction Design System

> Every HUD element, card, modal, toast, and future menu tab (including Round 3's Collection Journal & Cabin Decorate UI) MUST follow this specification so Solstice Fjord stays cohesive, warm, tactile, and hand-crafted on mobile portrait, mobile landscape, and desktop.

---

## 1. Color Palette (Storybook Warm & Cozy)

**Golden Rules:**
- **NO pure black (`RGB(0, 0, 0)` / `Color3.new(0, 0, 0)`)** anywhere in the UI.
- **NO pure white (`RGB(255, 255, 255)` / `Color3.new(1, 1, 1)`)** anywhere in the UI.
- Always pair dark espresso ink (`C_INK`) on cream/amber surfaces and warm cream (`C_CREAM_TEXT`) on saturated coral/teal buttons for high contrast over bright golden sunsets and dark starlit skies.

| Token | RGB | Hex | Transparency | Usage |
|---|---|---|---|---|
| `C_CREAM` | `(250, 244, 232)` | `#FAF4E8` | `0.04–0.14` | Primary panels, top pills, bottom sheet, Photo Bar, toasts |
| `C_CREAM_SOFT` | `(242, 233, 216)` | `#F2E9D8` | `0.05–0.20` | Recessed trays, segmented tab rail, audio slider tracks |
| `C_CARD` | `(253, 249, 241)` | `#FDF9F1` | `0.04–0.10` | Elevated inner cards, inactive buttons, utility strip circles |
| `C_BORDER` | `(214, 195, 168)` | `#D6C3A8` | `0.25–0.45` | Soft panel & card `UIStroke` borders |
| `C_AMBER` | `(238, 166, 86)` | `#EEA656` | `0.04–0.12` | Sunset amber primary accent (active menu, Deploy Glider, highlights) |
| `C_CORAL` | `(228, 126, 102)` | `#E47E66` | `0.06–0.14` | Warm coral secondary accent (discovered viewpoints, Photo Exit/highlight) |
| `C_SAGE` | `(134, 174, 142)` | `#86AE8E` | `0.08–0.18` | Soft sage nature accent (seasons, trails, active chips) |
| `C_TEAL` | `(98, 162, 164)` | `#62A2A4` | `0.08–0.18` | Soft coastal teal highlight (sky/weather active pills, water accents) |
| `C_MINT` | `(122, 192, 156)` | `#7AC09C` | `0.06–0.14` | Muted mint success (Reel In!, Snap, Auto Cycle, slider fill) |
| `C_INK` | `(66, 48, 38)` | `#423026` | `0` | Primary warm brown espresso text & dark icon strokes |
| `C_MUTED` | `(130, 108, 92)` | `#826C5C` | `0` | Secondary warm cocoa captions, subtitles & metadata |
| `C_CREAM_TEXT` | `(252, 247, 238)` | `#FCF7EE` | `0` | Light cream typography on coral / teal / saturated fills |
| `C_SHADOW` | `(78, 56, 40)` | `#4E3828` | `0.82–0.88` | Soft warm drop shadow behind floating panels & pills |
| `C_WARM_WHITE` | `(252, 246, 234)` | `#FCF6EA` | animated | Arrival transition veil & soft photo shutter flash |

---

## 2. Typography

- **Single Font Family Everywhere:** `Enum.Font.Nunito` (`rbxasset://fonts/families/Nunito.json`).
- Use `FontFace` weights via safe `pcall` where supported (`Bold`, `SemiBold`, `Medium`, `Regular`), keeping `Font = Enum.Font.Nunito` set explicitly on all `TextLabel` and `TextButton` instances.
- **Type Scale:**
  - **Title (`22px`, Bold):** Welcome card title (`Solstice Fjord`), major sheet hero headers.
  - **Heading (`14px`, Bold/SemiBold):** Landmark card names, button labels on major CTAs, toast titles.
  - **Body / Button (`13px`, SemiBold):** Sheet choice buttons, context pill CTA, filter labels, card descriptions.
  - **Pill / Meta (`12px`, SemiBold/Medium):** Location pill (`Solstice River Bridge · 34m · Summer`), audio row titles, photo bar labels.
  - **Eyebrow / Micro (`11px`, Bold uppercase or Medium):** Section headings, percentages, muted helper hints.

---

## 3. Shape, Surfaces & Elevation Rules

- **Large `UICorner` Radii on Everything:**
  - Bottom sheet (`UnifiedGlassSheet`): `24px`
  - Photo Mode capsule (`PhotoBar`): `20px`
  - Welcome card & Floating toasts (`ToastBanner`): `18px`
  - Feature & journal cards (`TravelCard`, `ViewpointCard`, `FishCard`): `16px`
  - Tab rail & Standard interactive buttons: `14px`
  - Top location pill, Utility circles, Context pill, Swatch badges, Audio tracks: `999px`
- **Soft `UIStroke`:**
  - Panels (`sheet`, `photoBar`, `welcomeBox`, `toastFrame`): `1.5px` thickness, `C_BORDER` (`Transparency = 0.25–0.38`) or accent color (`C_AMBER`/`C_CORAL`) on focus cards.
  - Buttons & cards: `1px` thickness, `C_BORDER` (`Transparency = 0.35–0.55`).
- **Subtle `UIGradient`:**
  - Vertical `90°` cream warmth tint on panels and cream buttons: `RGB(254, 250, 242)` (`0.0`) -> `RGB(242, 232, 214)` (`1.0`).
- **Soft Drop Shadows (`ZIndexBehavior.Sibling` Safe Pattern):**
  - Under `ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling`, never parent an oversized shadow frame *inside* a button or panel (Roblox draws children on top of their parent!).
  - Place each soft shadow `Frame` as an **`Active = false` sibling** directly behind its target container at `ZIndex = panel.ZIndex - 1`, colored `C_SHADOW` at `BackgroundTransparency = 0.84–0.88`, offset `+3px` Y (`+4px` width/height), syncing visibility/position/size smoothly.
- **Fixed `4px` Spacing Scale:**
  - Allowed gutters, paddings & gaps: `4px`, `8px`, `12px`, `16px`, `20px`, `24px` (plus `36px`/`40px`/`44px` minimum mobile touch targets).

---

## 4. Motion Rules (`TweenService` Only)

All UI motion uses smooth `TweenService` curves — never harsh, snappy, or jarring pops (except snapping immediately when `InteractionRegistry.TestMode == true` for deterministic hit-test audits).

| Interaction | Properties | Duration & Curve |
|---|---|---|
| **Button Press** (`MouseButton1Down` / touch start) | `UIScale.Scale -> 0.96` | `0.10s`, `Quad`, `Out` |
| **Button Hover** (`MouseEnter`) | `UIScale.Scale -> 1.04` | `0.14s`, `Quad`, `Out` |
| **Button Release / Leave** | `UIScale.Scale -> 1.00` | `0.16s`, `Quad`, `Out` |
| **Bottom Sheet Open** | `Position` slide up `+24px -> 0` + `UIScale 0.96 -> 1.0` + `BackgroundTransparency 0.45 -> 0.06` | `0.32s`, `Back`, `Out` |
| **Bottom Sheet Close** | `Position` slide down `+18px` + `BackgroundTransparency -> 0.65` then hide | `0.18s`, `Sine`, `Out` |
| **Tab Switch** | `sheetBody.Position` settle `(12, 62) -> (12, 56)` + fresh label `TextTransparency` fade `0.55 -> 0` | `0.16s`, `Sine`, `Out` |
| **Toast Float In / Out** | Float up `Y: 64 -> 54` (`0.28s Sine Out`); fade away softly after `3.2s` (`0.36s Sine Out`) | `0.28s–0.36s`, `Sine`, `Out` |

---

## 5. Audio Feedback Rules

- **Every Button Tap:** Fires `clientBus:Fire({ type = "PlayUiTap" })` -> gentle wooden pebble tap (`SoundCatalog.Presets.UiTap`).
- **Menu Open / Close:** Fires `PlayMenuOpen` when expanding `UnifiedGlassSheet` and `PlayMenuClose` when dismissing it (`MenuBtn` / `CloseSheetBtn`).
- Volume respects `currentProfile.preferences.audioMuted` and `Chimes` channel level, strictly normalized and capped.

---

## 6. Mobile Safe Areas & Ergonomics

- `SolsticeHUD.DisplayOrder = 10`, `IgnoreGuiInset = false` with `ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets`.
- **Top-Left `BiomePill`:** `Position = (12, 8)`, `UISizeConstraint(124..256 x 36)`, `Size = UDim2.new(1, -168, 0, 36)` — never overlaps the Top-Right `UtilityStrip` (`136px` wide) or Roblox top bar.
- **Bottom-Center `ContextActionPill`:** Centered horizontally (`AnchorPoint = (0.5, 1)`), `172x44` at bottom `-18px`, keeping `> 150px` clear of left thumbstick and right jump button on phones in both portrait & landscape.
- **ScrollingFrame Touch Fix:** `sheetBody.ZIndex = 16`; every interactive `TextButton` inside uses `ZIndex >= 20`, `Active = true`, `Interactable = true`, and explicit `LayoutOrder` with `SortOrder = Enum.SortOrder.LayoutOrder`.
- **Icon Pipeline:** Every icon renders through `src/shared/IconCatalog.luau` (`CustomOverrides` lookup with crisp non-interactive geometric placeholders).
