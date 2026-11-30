# DocScope Flutter Frontend: Design Audit and Redesign Notes

## Overall diagnosis
The app looks AI-generated for one main reason: **every element is trying to be noticed.**

- Seven saturated accent colours (blue, cyan, green, amber, red, violet, amber-accent) are used decoratively, not to mean anything.
- Nearly every chip, banner, icon and card gets the same treatment: a tinted fill plus a tinted border.
- There are coloured top strips on cards, "LIVE" pills, and solid colour squares behind icons.
- The copy reads like marketing jargon: "Sovereign", "God-Mode", "Asynchronous Ingestion Pipeline Active".

When everything is emphasised, nothing is, and the eye has nowhere to rest. Claude.ai feels calm because it uses one warm neutral palette, one accent used rarely, two font weights, and lots of space.

## 1. Colour palette and contrast
| Issue | Where | Advice |
|---|---|---|
| Cold navy and slate (`#090D16` / `#1E293B`) is the default Tailwind "SaaS dashboard" look | Every screen's background and cards | Warm graphite neutrals (`#1A1917` page, `#201F1C` sidebar, `#272623` cards) |
| A rainbow of accents with no meaning: users blue, documents green, queries cyan, flagged amber | Dashboard stat cards, bar chart, login feature cards | One brand accent (clay `#E0896A`). Green, amber and red only for real status |
| White text on bright green fails contrast (about 2.5:1) | "Upload Documents" button, "Resolve" buttons, green snackbars | Separate fill-safe tones (`emeraldSolid` and the others, all ≥5:1 with white) |
| `violet` and `cyan` are the same colour | Owner dashboard tier pie: "Trial" and "Pro" slices are identical | Give each tier a distinct colour |
| `textSecondary` and `textMuted` are the same hex value, so there is no third level of text | All captions and metadata | Three distinct steps (12.7 / 7.4 / 5.1 : 1 on cards) |
| Blue-tinted active nav, user chip and badges compete with the page content | Sidebar, user chip, users table | Neutral selected state; accent only on the active icon |

## 2. Typography
| Issue | Where | Advice |
|---|---|---|
| Inter everywhere, the most common choice in generated UIs | Whole app | IBM Plex Sans for the UI, Source Serif 4 for page titles, IBM Plex Mono for code and IDs |
| 9–10px text (41 uses at 10px, 10 at 9–9.5px) | Chunk counts, dates, tech tags, "LIVE" pills, nav descriptions, demo label | 11px minimum, and 13–14px for anything you need to read |
| Heavy weights (w700/w800) on labels, buttons and titles | Buttons, "AI Brief", brand, owner titles | 400 for body, 500 for emphasis, 600 for numbers and card titles |
| Page titles (18px) barely larger than card titles (16px), so weak hierarchy | "Documents", "User Management", "Query History" | 28px serif page title, 15px card titles, 14px body |
| Uppercase mono micro-labels | "ENTERPRISE DOCUMENT VAULT • ON-PREMISE", "1-CLICK DEMO ACCESS" | Sentence case and a normal size |

## 3. Spacing and alignment
- **Stat cards are 210px tall** while showing only an icon, a number and two labels, so about 50% of each card is empty (admin dashboard). Advice: about 132px, with the label above the number.
- **Cramped document rows.** The filename, ext chip, dept, status, chunks and error are stacked with 2–3px gaps. Advice: 6px between lines, and 14px filenames.
- **Header actions sit top-aligned against a two-line title**, so they look like they're floating. Advice: centre-align the actions with the title block.
- **Spacing in the code doesn't follow the 8-point scale:** the tokens `s14 = 12` and `r24 = 16` say one thing and are another. Advice: keep only true tokens. The aliases are kept so nothing breaks.

## 4. Layout and visual hierarchy
- **Two competing primary buttons:** "Seed Demo Vault" (blue) next to "Upload Documents" (green) (documents). Advice: Upload is the primary action; Seed becomes a quiet secondary button. Better still, hide Seed outside demo mode.
- **The processing banner looks like an alarm** (blue border, bold heading, tech tag) for a routine background task. Advice: a neutral card with one line of plain text.
- **The bar chart plots unrelated quantities** (docs, users, queries/2, alerts) in six colours; the code calls the data "simulated". Advice: neutral plus status colours. Better: a real queries-over-time chart.
- **The answer card has a coloured top strip and a robot avatar**, which reads as a chatbot template (query). Advice: a plain card, and the user's message as a soft neutral bubble.
- **Each alert card has a red border, red icon tile, amber pill and blue user pill**, which is alarm fatigue (alerts). Advice: neutral cards; one red indicator for severity.
- **Empty states use big solid green circles** (documents, alerts). Advice: a muted outline icon.

## 5. Components
- **Cards:** shadows plus borders plus coloured top strips. Advice: flat cards with only a hairline border.
- **Buttons:** 48px everywhere on desktop looks chunky, and there's no secondary style. Advice: 44px primary plus a bordered neutral secondary.
- **Inputs:** the query bar draws a box inside a box, because the theme's border leaks into the collapsed TextField. Advice: one clean field.
- **Badges and chips:** tinted fill plus a 35% tinted border plus an icon. Advice: tinted fill only, 6px radius, 12px text.
- **Icon tiles:** solid colour squares with white icons before card titles. This is the most recognisable AI-template pattern. Advice: a bare icon, or none.
- **Users table:** blue ADMIN / cyan EMPLOYEE pills and a red "Deactivate" button on every row. Advice: quiet text role labels; a neutral ghost button that turns red on hover or in the confirm step.
- **Snackbars and tooltips:** Material defaults with saturated fills. Advice: a floating dark neutral snackbar.

## 6. Sidebar and navigation
- **Admin and owner sidebars are built differently.** The owner version has descriptions under each item, a cyan icon, a dot and a "PRO" pill. Advice: one shared nav style.
- **The brand subtitle is truncated:** "Sovereign AI Knowledge Va…" in blue 10px. Advice: the company name, then the role in muted 12px.
- **The user chip duplicates the role** ("admin / Administrator") inside a tinted blue box. Advice: a neutral chip, or move the user to the sidebar footer.
- **"Documentation" in the footer does nothing** (the tap handler is empty). Advice: wire it up or remove it.
- **Mobile bottom navigation has 5 tabs**, but the admin role has 7 sections; Alerts is hidden in the ⋮ menu. Advice: put Alerts in the tabs instead of Audit.

## 7. Consistency across screens
- 225 inline `withOpacity` tints and 349 direct `GoogleFonts.inter` calls bypass the theme, which is why the screens have drifted apart. Advice: all text goes through `DS.sans/serif/mono` and all colour through `DS` tokens.
- The registration success screen hardcodes a different green (`#16A34A`).
- Titles mix styles: "Master Command Center", "Sovereign Dashboard", "Security Dashboard", "God-Mode Active".

## 8. Responsiveness
- On narrow screens, the login page's four feature cards push the login form below the fold. Advice: on mobile show only the login card, with a one-line tagline above it.
- Breakpoints are inconsistent: 600, 620, 650, 700 and 900 are all used. Advice: standardise on 600 (mobile) and 1000 (wide).
- Document-row action buttons are about 30px, below the 44–48px touch target.

## 9. Accessibility
- Contrast failures: white on green (2.5:1), white on cyan, and 9px grey text.
- Meaning carried by colour alone in badges.
- Small touch targets on document-row actions.
- "Injection: 41/100 MEDIUM" on ordinary questions makes normal queries look dangerous. This is a scoring calibration problem as much as a design one.

## 10. Copy
"Sovereign", "God-Mode Active", "Master Command Center", "Asynchronous Ingestion Pipeline Active", "Celery + ChromaDB", "1-Click AI Executive Briefing & Risk Radar", and tech-stack lists on the login page all make the product feel generated.

Advice: plain language users act on. Keep architecture details for the FYP report and the Documentation page. Copy was **not** changed (styling only, as requested).

## 11. Charts
- The pie labels are white on bright slices, which is unreadable. Advice: deeper slice colours.
- The bar chart uses six arbitrary colours. Advice: neutral bars plus status colours.

## Fonts on an air-gapped install
`google_fonts` downloads fonts at runtime. On an offline deployment it silently falls back to the default font; this was already true of the old Inter setup. To fix it:
1. Put the IBM Plex Sans, IBM Plex Mono and Source Serif 4 `.ttf` files in `assets/google_fonts/`.
2. Register that folder under `assets:` in `pubspec.yaml`.
