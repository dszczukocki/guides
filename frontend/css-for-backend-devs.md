# CSS for Backend Developers

A practical guide for someone who writes Java, knows HTML and JavaScript, and gets stuck the moment styling starts.

**How to use this:** don't read it end to end. Read §1–§4 once (30 min), copy §2 into your project, then jump to whatever section matches the thing you're building. Every snippet is production-usable as-is.

---

## 1. The mental model

Three ideas explain 90% of CSS confusion.

**1. CSS is declarative constraint solving, not imperative code.** You don't say "put this here." You declare rules; the browser's layout engine resolves them. When output surprises you, the algorithm didn't break — your inputs were incomplete. Same debugging posture as an unexpected SQL query plan.

**2. Every element is a box, and boxes belong to a layout context.** A box's behaviour depends on its *parent's* layout mode. The same `<div>` behaves completely differently inside a flex container vs. a grid container vs. normal flow. When something won't move, you're usually setting properties that its parent's layout mode ignores.

**3. The cascade resolves conflicts by specificity, then source order.** Multiple rules can target the same element. The winner is decided by a scoring algorithm, not by which one you wrote most recently (mostly). See §4.

Two categories of element you must know:

| Type | Examples | Behaviour |
|---|---|---|
| Block | `div`, `p`, `h1`, `section`, `form` | Full width available, stack vertically, respect width/height |
| Inline | `span`, `a`, `strong`, `em` | Only as wide as content, sit in a line, **ignore width/height and vertical margins** |

That last cell is the source of a huge share of beginner frustration. If setting `width` on something does nothing, it's inline. Fix: `display: block` or `display: inline-block` — or put it in a flex/grid container, which makes children behave like blocks automatically.

---

## 2. Boilerplate: paste this before writing anything else

This is your `pom.xml` equivalent — the base every project starts from. Two files.

### `reset.css`

Browser defaults are inconsistent and mostly wrong for app UI. Normalize them once.

```css
*, *::before, *::after {
  box-sizing: border-box;   /* width includes padding + border. Non-negotiable. */
}

* {
  margin: 0;                /* kill all default margins, add them back deliberately */
}

html {
  -webkit-text-size-adjust: 100%;
}

body {
  min-height: 100dvh;       /* dvh = dynamic viewport height, correct on mobile */
  line-height: 1.5;
  -webkit-font-smoothing: antialiased;
}

img, picture, video, svg, canvas {
  display: block;           /* removes the mysterious 4px gap under images */
  max-width: 100%;          /* images never overflow their container */
}

input, button, textarea, select {
  font: inherit;            /* form controls do NOT inherit fonts by default */
  color: inherit;
}

p, h1, h2, h3, h4, h5, h6 {
  overflow-wrap: break-word; /* long unbroken strings don't blow out layout */
}

h1, h2, h3, h4, h5, h6 {
  line-height: 1.1;
  text-wrap: balance;        /* headings wrap evenly instead of one orphan word */
}
```

### `tokens.css`

Custom properties = your constants file. Define values once, reference everywhere. This is the single highest-leverage habit for making CSS look intentional instead of random.

```css
:root {
  /* Color — semantic names, not "blue1" */
  --color-bg:          #ffffff;
  --color-surface:     #f6f7f9;
  --color-border:      #dfe3e8;
  --color-text:        #1a1d21;
  --color-text-muted:  #6b7280;
  --color-primary:     #2563eb;
  --color-primary-dark:#1d4ed8;
  --color-danger:      #dc2626;
  --color-success:     #16a34a;

  /* Spacing scale — ONLY use these values for padding/margin/gap */
  --space-1: 0.25rem;   /*  4px */
  --space-2: 0.5rem;    /*  8px */
  --space-3: 0.75rem;   /* 12px */
  --space-4: 1rem;      /* 16px */
  --space-6: 1.5rem;    /* 24px */
  --space-8: 2rem;      /* 32px */
  --space-12: 3rem;     /* 48px */
  --space-16: 4rem;     /* 64px */

  /* Type scale */
  --text-sm:   0.875rem;
  --text-base: 1rem;
  --text-lg:   1.125rem;
  --text-xl:   1.5rem;
  --text-2xl:  2rem;

  /* Everything else */
  --radius:    8px;
  --radius-sm: 4px;
  --shadow-sm: 0 1px 2px rgb(0 0 0 / 0.06);
  --shadow-md: 0 4px 12px rgb(0 0 0 / 0.10);
  --font-sans: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
  --font-mono: ui-monospace, "SF Mono", Menlo, Consolas, monospace;
  --transition: 150ms ease;
}

body {
  font-family: var(--font-sans);
  font-size: var(--text-base);
  color: var(--color-text);
  background: var(--color-bg);
}
```

**Rule to follow religiously:** if you're typing a raw number for padding, margin, gap, or a colour hex outside `tokens.css`, stop. Use a token. Arbitrary values (`padding: 13px`, `margin-top: 7px`) are what make homemade UI look homemade.

`rem` = relative to root font size (16px default). Use `rem` for spacing and type, `px` for borders and tiny radii.

---

## 3. Box model and sizing

Every box: content → padding → border → margin.

```
┌─── margin (outside, transparent, pushes others away) ──┐
│ ┌─── border ─────────────────────────────────────────┐ │
│ │ ┌─ padding (inside, has background colour) ──────┐ │ │
│ │ │              content                           │ │ │
│ │ └────────────────────────────────────────────────┘ │ │
│ └────────────────────────────────────────────────────┘ │
└────────────────────────────────────────────────────────┘
```

**Padding vs margin:** padding is space *inside* the element (background colour extends into it, clicks land in it). Margin is space *between* elements. Backgrounds and borders make the difference obvious.

**`box-sizing: border-box`** (set in §2) means `width: 300px` results in a box that is actually 300px wide, padding and border included. Without it, width means *content* width and you're doing arithmetic all day.

### Sizing rules that matter

```css
.el {
  width: 100%;        /* % of the PARENT's width */
  max-width: 640px;   /* cap — use this instead of fixed width, nearly always */
  min-height: 200px;  /* floor — content can push it taller */
}
```

Prefer `max-width` over `width`. Prefer `min-height` over `height`. Fixed heights cause overflow the moment content grows; that's how you get clipped text in production and not on your machine.

### Margin collapse (the classic "why is there a gap?")

Adjacent vertical margins between block siblings **merge into one** — 20px + 30px = 30px, not 50px. It also leaks through: a child's top margin can push its parent down.

Don't learn the workarounds. Avoid the situation: use `gap` in flex/grid containers instead of margins between children. Collapse doesn't happen inside flex or grid.

---

## 4. Selectors and the cascade

### Selectors you'll actually use

```css
.card              { }  /* class — your default, use this 95% of the time */
.card .title       { }  /* descendant: .title anywhere inside .card */
.card > .title     { }  /* direct child only */
.card.is-active    { }  /* element with BOTH classes (no space!) */
input[type="text"] { }  /* attribute */
li:first-child     { }  /* structural pseudo-class */
a:hover            { }  /* state */
.item + .item      { }  /* any .item preceded by a sibling .item — great trick */
```

### Specificity

Score per rule: **inline style = 1000, `#id` = 100, `.class`/`[attr]`/`:hover` = 10, `element`/`::before` = 1.** Highest score wins. Tie → the rule written last wins.

```css
#sidebar .btn { color: red;  }   /* 110 */
.btn.btn-primary { color: blue; }/* 20  → loses, even if written later */
```

**Practical rules:**
- Style with classes only. Never use `#id` selectors for styling (they're 10× a class and impossible to override cleanly).
- Keep selectors short: `.card__title`, not `.page .content .card div h3`.
- `!important` is the `synchronized` of CSS — occasionally the only answer, usually a sign of a design problem. If you need it to beat your own code, fix the specificity instead.
- Losing to a third-party stylesheet (Bootstrap, a widget) is the legitimate `!important` case.

### Inheritance

Some properties inherit from parent to child: `color`, `font-*`, `line-height`, `text-align`, `visibility`. Layout properties (`padding`, `border`, `background`, `width`, `display`) do **not**. That's why setting `font-family` on `body` works but `border` on `body` doesn't cascade down.

---

## 5. Layout I: Flexbox (one dimension)

Flexbox handles a row or a column. It's your default for ~70% of layout work: toolbars, nav bars, button groups, card internals, form rows, anything centred.

You set properties on the **container**; children respond.

```css
.container {
  display: flex;
  flex-direction: row;      /* row (default) | column */
  gap: var(--space-4);      /* space between children — use this, not margins */
  justify-content: center;  /* alignment ALONG the main axis */
  align-items: center;      /* alignment ACROSS the main axis */
  flex-wrap: wrap;          /* allow wrapping to a new line when out of room */
}
```

The one thing to internalize: `justify-content` works along the direction of `flex-direction`, `align-items` works perpendicular to it. Flip `flex-direction` to `column` and the two swap meaning. If an alignment property "isn't working," you're almost always using the wrong one of these two.

`justify-content` values: `flex-start` · `center` · `flex-end` · `space-between` · `space-around` · `space-evenly`.

### On the children

```css
.child {
  flex: 1;        /* grow to fill leftover space, share equally with other flex:1 */
  flex: 0 0 200px;/* don't grow, don't shrink, be exactly 200px */
  flex-shrink: 0; /* never let this get squashed (icons, avatars, buttons) */
  margin-left: auto; /* push THIS and everything after it to the right */
}
```

### Recipes

```css
/* Nav bar: logo left, links right */
.navbar { display: flex; align-items: center; gap: var(--space-6); }
.navbar .logo { margin-right: auto; }

/* Perfect centering, horizontal and vertical */
.center { display: flex; justify-content: center; align-items: center; }

/* Sidebar + main content that fills the rest */
.layout { display: flex; gap: var(--space-6); }
.layout .sidebar { flex: 0 0 260px; }
.layout .main    { flex: 1; min-width: 0; }  /* min-width:0 prevents overflow */

/* Media object: icon left, text right, text wraps properly */
.media { display: flex; gap: var(--space-3); align-items: flex-start; }
.media .icon { flex-shrink: 0; }

/* Footer pinned to bottom even on short pages */
.page { display: flex; flex-direction: column; min-height: 100dvh; }
.page .content { flex: 1; }
```

`min-width: 0` on a flex child is a real fix, not a hack: flex items default to `min-width: auto`, meaning they refuse to shrink below their content. That's why long text or a wide table blows out your layout. This one line solves it.

---

## 6. Layout II: Grid (two dimensions)

Use grid for page structure and for anything with rows *and* columns.

```css
.grid {
  display: grid;
  grid-template-columns: 200px 1fr 200px;  /* fr = fraction of leftover space */
  gap: var(--space-4);
}
```

### The two patterns that cover most needs

```css
/* 1. Responsive card grid — no media queries needed.
      As many columns as fit, each at least 260px wide. */
.card-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
  gap: var(--space-6);
}

/* 2. App shell with named areas */
.app {
  display: grid;
  min-height: 100dvh;
  grid-template-columns: 260px 1fr;
  grid-template-rows: auto 1fr auto;
  grid-template-areas:
    "header  header"
    "sidebar main"
    "footer  footer";
}
.app > header  { grid-area: header;  }
.app > .side   { grid-area: sidebar; }
.app > main    { grid-area: main;    }
.app > footer  { grid-area: footer;  }
```

`grid-template-areas` is the closest CSS gets to self-documenting layout — the ASCII picture *is* the config.

Placing individual items:

```css
.wide { grid-column: span 2; }      /* spans 2 columns */
.full { grid-column: 1 / -1; }      /* first line to last line — full width */
```

**Flex or grid?** One direction and content-sized items → flex. Rows *and* columns, or a defined structure → grid. Both work for most things; don't agonize.

---

## 7. Spacing: use a system, not vibes

Three rules:

1. **All spacing comes from the scale** in `tokens.css`. Never `padding: 13px`.
2. **Use `gap` for space between siblings.** It only exists on the parent, so nothing double-applies and nothing collapses.
3. **When you can't use gap** (normal document flow, e.g. rendered markdown), use the "owl" — margin only *between* elements, never before the first:

```css
.stack > * + * { margin-top: var(--space-4); }
```

Read as: "every child that follows another child." No stray margin at the top or bottom of the container.

Also: **consistency beats correctness.** A layout that uses 16px everywhere looks designed. One that uses 15px, 18px, and 20px looks broken, even though no individual value is wrong.

---

## 8. Typography

```css
body {
  font-family: var(--font-sans);
  font-size: 1rem;      /* never below 16px for body text on mobile */
  line-height: 1.5;     /* unitless — 1.5x the element's own font-size */
  color: var(--color-text);
}

h1 { font-size: var(--text-2xl); font-weight: 650; letter-spacing: -0.02em; }
h2 { font-size: var(--text-xl);  font-weight: 600; }

/* Readability: never let a paragraph run the full width of a wide screen */
.prose { max-width: 65ch; }   /* ch ≈ width of "0" — 45–75ch is the sweet spot */
```

Four quick wins:
- **Unitless `line-height`.** `1.5`, not `24px` — it scales with font size on every child.
- **Tighter is bigger.** Big headings want `line-height: 1.1` and slightly negative `letter-spacing`; body text wants `1.5`+.
- **Limit line length.** `max-width: 65ch` on text blocks instantly makes a page feel professional.
- **Fluid sizing** without media queries: `font-size: clamp(1.5rem, 4vw, 2.5rem);` — min, preferred, max.

Muted text: `color: var(--color-text-muted)` rather than shrinking the font. Hierarchy through contrast beats hierarchy through size.

---

## 9. Colour and dark mode

Custom properties make theming trivial: swap the variable values, and every rule that references them updates.

```css
:root {
  color-scheme: light dark;   /* tells the browser to theme scrollbars, form controls */
}

@media (prefers-color-scheme: dark) {
  :root {
    --color-bg:         #14161a;
    --color-surface:    #1d2026;
    --color-border:     #2e333d;
    --color-text:       #e8eaed;
    --color-text-muted: #9aa1ac;
  }
}

/* Manual toggle: set data-theme="dark" on <html> from JS */
[data-theme="dark"] {
  --color-bg: #14161a;
  /* ...same overrides */
}
```

Practical notes:
- Modern colour syntax uses spaces and a slash for alpha: `rgb(0 0 0 / 0.1)`, `hsl(220 90% 56% / 0.5)`.
- Use `hsl()` when you need related shades — same hue, change lightness.
- Dark mode isn't inverted light mode: reduce contrast slightly (`#e8eaed`, not `#fff`), and use lighter *surfaces* rather than shadows for elevation.

---

## 10. Responsive design

Write mobile styles first, then add complexity for larger screens via `min-width` queries. This is easier because mobile layout is mostly "a single column," which is also the default.

```css
.layout {
  display: grid;
  gap: var(--space-6);
  grid-template-columns: 1fr;         /* mobile: stacked */
}

@media (min-width: 48rem) {           /* 768px — tablet and up */
  .layout { grid-template-columns: 260px 1fr; }
}

@media (min-width: 64rem) {           /* 1024px — desktop */
  .layout { grid-template-columns: 260px 1fr 300px; }
}
```

Required in your `<head>`, or none of this works on phones:

```html
<meta name="viewport" content="width=device-width, initial-scale=1">
```

Prefer techniques that need no breakpoints at all:

```css
/* Auto-responsive grid (§6) */
grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));

/* Fluid type and spacing */
font-size: clamp(1rem, 2.5vw, 1.25rem);

/* Centred page container with breathing room on small screens */
.container {
  width: 100%;
  max-width: 1200px;
  margin-inline: auto;
  padding-inline: var(--space-4);
}
```

Breakpoints to standardise on: 640 / 768 / 1024 / 1280px. Pick sizes where *your* layout breaks, not device names.

---

## 11. Component recipes

Copy, rename, adjust tokens.

### Buttons

```css
.btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: var(--space-2);
  padding: var(--space-2) var(--space-4);
  border: 1px solid transparent;
  border-radius: var(--radius-sm);
  font-size: var(--text-sm);
  font-weight: 550;
  line-height: 1.2;
  cursor: pointer;
  transition: background-color var(--transition), border-color var(--transition);
  white-space: nowrap;
}
.btn--primary { background: var(--color-primary); color: #fff; }
.btn--primary:hover { background: var(--color-primary-dark); }

.btn--secondary {
  background: var(--color-bg);
  border-color: var(--color-border);
  color: var(--color-text);
}
.btn--secondary:hover { background: var(--color-surface); }

.btn:disabled { opacity: 0.5; cursor: not-allowed; }

.btn:focus-visible {                 /* keyboard focus only, not mouse clicks */
  outline: 2px solid var(--color-primary);
  outline-offset: 2px;
}
```

Never `outline: none` without providing a replacement — it makes the app unusable by keyboard and is an accessibility failure.

### Card

```css
.card {
  background: var(--color-bg);
  border: 1px solid var(--color-border);
  border-radius: var(--radius);
  padding: var(--space-6);
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  gap: var(--space-3);
}
.card__title { font-size: var(--text-lg); font-weight: 600; }
.card__body  { color: var(--color-text-muted); flex: 1; }
.card__footer{ display: flex; gap: var(--space-2); margin-top: var(--space-2); }
```

`flex: 1` on the body makes footers align across a row of cards of differing content length.

### Form

```css
.field { display: flex; flex-direction: column; gap: var(--space-2); }

.field label { font-size: var(--text-sm); font-weight: 550; }

.field input,
.field select,
.field textarea {
  padding: var(--space-2) var(--space-3);
  border: 1px solid var(--color-border);
  border-radius: var(--radius-sm);
  background: var(--color-bg);
  width: 100%;
  transition: border-color var(--transition), box-shadow var(--transition);
}

.field input:focus {
  outline: none;
  border-color: var(--color-primary);
  box-shadow: 0 0 0 3px rgb(37 99 235 / 0.15);   /* focus ring without layout shift */
}

.field input[aria-invalid="true"] { border-color: var(--color-danger); }
.field .error { font-size: var(--text-sm); color: var(--color-danger); }

/* Whole form */
.form { display: flex; flex-direction: column; gap: var(--space-4); max-width: 480px; }
.form__row { display: flex; gap: var(--space-4); }
.form__row > * { flex: 1; }
```

Use `box-shadow` for focus rings rather than changing `border-width` — shadows don't take up space, so nothing jumps.

### Table

```css
.table { width: 100%; border-collapse: collapse; font-size: var(--text-sm); }

.table th,
.table td {
  padding: var(--space-3) var(--space-4);
  text-align: left;
  border-bottom: 1px solid var(--color-border);
}

.table th {
  font-weight: 600;
  color: var(--color-text-muted);
  background: var(--color-surface);
  position: sticky; top: 0;         /* sticky header when scrolling */
}

.table tbody tr:hover { background: var(--color-surface); }
.table td.numeric { text-align: right; font-variant-numeric: tabular-nums; }

/* Wrap in this so wide tables scroll instead of breaking the page */
.table-wrap { overflow-x: auto; }
```

`tabular-nums` makes digits monospaced so numeric columns line up. Small detail, big polish.

### Alerts / badges

```css
.alert {
  padding: var(--space-3) var(--space-4);
  border-radius: var(--radius-sm);
  border-left: 3px solid;
  font-size: var(--text-sm);
}
.alert--error   { background: #fef2f2; border-color: var(--color-danger);  color: #991b1b; }
.alert--success { background: #f0fdf4; border-color: var(--color-success); color: #166534; }

.badge {
  display: inline-block;
  padding: 2px var(--space-2);
  border-radius: 999px;         /* pill */
  font-size: 0.75rem;
  font-weight: 600;
  background: var(--color-surface);
  color: var(--color-text-muted);
}
```

### Modal — use the native `<dialog>`

Don't hand-roll this. `<dialog>` gives you focus trapping, Esc to close, and backdrop for free.

```html
<dialog id="confirm" class="modal">
  <h2>Delete record?</h2>
  <div class="modal__actions">
    <button class="btn btn--secondary" onclick="confirm.close()">Cancel</button>
    <button class="btn btn--primary">Delete</button>
  </div>
</dialog>
<script>confirm.showModal()</script>
```

```css
.modal {
  border: none;
  border-radius: var(--radius);
  padding: var(--space-6);
  max-width: 420px;
  box-shadow: var(--shadow-md);
}
.modal::backdrop { background: rgb(0 0 0 / 0.45); }
.modal__actions { display: flex; justify-content: flex-end; gap: var(--space-2); margin-top: var(--space-6); }
```

### Text truncation

```css
.truncate {                       /* single line with … */
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.clamp-2 {                        /* exactly 2 lines, then … */
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
```

---

## 12. States, transitions, and the accessibility floor

```css
.item {
  transition: background-color 150ms ease, transform 150ms ease;
}
.item:hover  { background: var(--color-surface); }
.item:active { transform: scale(0.98); }
```

Transition **specific properties**, never `transition: all` — `all` causes jank and animates things you didn't intend.

Only animate `transform` and `opacity` when possible. Those are GPU-composited; animating `width`, `height`, `top`, or `margin` forces layout recalculation on every frame and stutters.

```css
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    transition-duration: 0.01ms !important;
  }
}
```

Baseline requirements, treat as non-optional:
- Visible `:focus-visible` styles on every interactive element.
- Body text contrast ≥ 4.5:1 against its background (DevTools shows the ratio in the colour picker).
- Never convey information by colour alone — pair with an icon or label.
- Don't disable zoom.

Toggle state from JS by adding/removing a class, not by writing inline styles:

```js
el.classList.toggle('is-open');   // CSS owns appearance, JS owns state
```

```css
.panel { display: none; }
.panel.is-open { display: block; }
```

---

## 13. Positioning and z-index

```css
position: static;    /* default — in normal flow */
position: relative;  /* offset from its normal spot; becomes an anchor for children */
position: absolute;  /* removed from flow; positioned vs nearest positioned ancestor */
position: fixed;     /* positioned vs the viewport; stays on scroll */
position: sticky;    /* normal until it hits the offset, then sticks */
```

The pairing you'll use constantly — badge on an avatar, close button in a corner:

```css
.parent { position: relative; }      /* THIS is what makes absolute work */
.badge  { position: absolute; top: -4px; right: -4px; }
```

Sticky header:

```css
.header { position: sticky; top: 0; z-index: 10; background: var(--color-bg); }
```

Sticky silently fails if any ancestor has `overflow: hidden`/`auto`/`scroll`. That's the first thing to check when it doesn't work.

### z-index and stacking contexts

`z-index` only applies to positioned elements (or flex/grid children). And it's **not global** — an element only competes with siblings inside its own stacking context. A child with `z-index: 9999` inside a parent with `z-index: 1` still loses to the parent's sibling with `z-index: 2`.

A new stacking context is created by: `position` + `z-index`, `opacity` < 1, any `transform`, `filter`, `will-change`, `isolation: isolate`, and flex/grid children with `z-index`.

Manage it with a scale rather than escalating numbers:

```css
:root {
  --z-dropdown: 100;
  --z-sticky:   200;
  --z-modal:    300;
  --z-toast:    400;
}
```

---

## 14. Debugging: the actual workflow

DevTools is your debugger; use it the same way you'd use one in an IDE. Open with F12, then:

1. **Inspect the element** (right-click → Inspect). The Styles panel shows every rule affecting it, in cascade order, with overridden declarations struck through. That instantly answers "why isn't my rule applying" — either it's crossed out (lost on specificity) or it isn't listed (selector doesn't match).
2. **Edit live.** Change values right in the panel, arrow keys to nudge by 1, Shift+arrow for 10. Iterate there, then copy the final values into your file. Do not iterate by editing files and refreshing — it's 10× slower.
3. **Computed tab** shows final resolved values and, expanded, which rule won.
4. **Box model diagram** at the bottom of Styles: hover any region to highlight it on the page. This is how you tell padding from margin at a glance.
5. Toggle `:hov` to force `:hover` / `:focus` states so you can style them without chasing the mouse.
6. **Layout tab** — checkboxes to overlay grid and flexbox lines on the page. Essential for grid work.

Fast diagnosis for the two most common bugs:

```css
/* "What is overflowing / where are the edges?" */
* { outline: 1px solid red !important; }

/* Find the element causing horizontal scroll: */
/* DevTools console */
document.querySelectorAll('*').forEach(e => {
  if (e.getBoundingClientRect().right > document.documentElement.clientWidth) console.log(e);
});
```

Checklist when a style "does nothing":
- Is the rule struck through in DevTools? → specificity, see §4.
- Is the selector even matching? → typo, or wrong nesting.
- Is the element `display: inline`? → width/height/vertical margins are ignored (§1).
- Is it a flex/grid child? → parent may control its size; check `flex`/`grid-column`.
- Cached stylesheet? → hard refresh (Ctrl+Shift+R).

---

## 15. Organising CSS in a real project

Naming: **BEM** — block, element, modifier. It's verbose, but it makes CSS greppable and kills specificity wars, which matters most on a team.

```css
.card { }              /* block: the component */
.card__title { }       /* element: a part of it */
.card--featured { }    /* modifier: a variant */
.is-active { }         /* state: applied and removed by JS */
```

File order matters, because later rules win ties:

```
1. reset.css       — normalize
2. tokens.css      — variables
3. base.css        — element defaults (body, a, h1…)
4. layout.css      — page shells, containers, grids
5. components/*    — one file per component
6. utilities.css   — single-purpose helpers, last so they can override
```

`@layer` makes that order explicit and immune to specificity accidents:

```css
@layer reset, base, components, utilities;
/* any rule in `utilities` beats any rule in `components`, regardless of specificity */
```

A handful of utilities is worth having:

```css
.hidden { display: none !important; }
.sr-only {                             /* visible to screen readers only */
  position: absolute; width: 1px; height: 1px;
  padding: 0; margin: -1px; overflow: hidden;
  clip-path: inset(50%); white-space: nowrap;
}
.flex-center { display: flex; align-items: center; justify-content: center; }
```

**Should you just use a framework?** Reasonable position: for internal tools and admin UIs where you want to stop thinking about CSS, use Tailwind (utility classes in HTML, no naming decisions, consistent scale by default) or a component library (Bootstrap, or a Java-friendly one like Vaadin). Everything in this guide still applies — Tailwind's `flex gap-4 items-center` is exactly the CSS in §5, and you cannot debug a framework you don't understand.

---

## 16. Gotchas that cost backend devs the most time

| Symptom | Cause | Fix |
|---|---|---|
| `width`/`height` ignored | Element is `display: inline` | `display: block` or `inline-block` |
| Unexpected vertical gap | Margin collapse | Use `gap` in a flex/grid parent |
| `position: absolute` goes to the page corner | No positioned ancestor | `position: relative` on the parent |
| `position: sticky` does nothing | An ancestor has `overflow: hidden` | Remove it, or move the element |
| `z-index: 9999` still hidden | Trapped in a stacking context | See §13; check ancestors' `transform`/`opacity` |
| Long text/table blows out flex layout | Flex items won't shrink below content | `min-width: 0` on the flex child |
| Horizontal scrollbar on mobile | Something fixed-width, or `100vw` + scrollbar | Use `max-width: 100%`; find it with the §14 snippet |
| Form inputs use the wrong font | Controls don't inherit fonts | `input, button, select, textarea { font: inherit; }` |
| Mystery 4px under an image | Images are inline; that's the text baseline | `img { display: block; }` |
| Style just won't apply | Specificity | Check the struck-through rule in DevTools |
| Nested percentage height does nothing | `height: %` needs a parent with a definite height | Use flex/grid, or `100dvh` at the top |
| Grid child overflows its cell | Default `min-width: auto` | `min-width: 0` or `overflow: hidden` on the item |

---

## 17. What to learn next (in this order)

1. Build one real page from §11 recipes without copying a template. That's the whole curriculum.
2. `:has()` — the "parent selector" you were told didn't exist: `.card:has(img) { … }`.
3. Container queries — style by *container* width instead of viewport width: `@container (min-width: 400px)`. This is the future of components.
4. `@layer` for large codebases.
5. CSS nesting (now native, no preprocessor needed).

References worth bookmarking: MDN (authoritative — search "mdn flexbox"), CSS-Tricks' "A Complete Guide to Flexbox" and "…to Grid" (the two best cheat sheets that exist), and caniuse.com before shipping anything new.

---

## Cheat sheet

```css
/* Centre anything */
display: flex; align-items: center; justify-content: center;

/* Centre a block horizontally */
max-width: 65ch; margin-inline: auto;

/* Responsive grid, no media queries */
display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 1.5rem;

/* Space between siblings */
gap: 1rem;                  /* flex/grid */
.stack > * + * { margin-top: 1rem; }   /* normal flow */

/* Push to the far end of a flex row */
margin-left: auto;

/* Fill remaining space */
flex: 1;   /* and add min-width: 0 if it might overflow */

/* Sticky header */
position: sticky; top: 0; z-index: 200;

/* Focus ring, no layout shift */
box-shadow: 0 0 0 3px rgb(37 99 235 / 0.15);

/* Fluid size */
font-size: clamp(1rem, 2.5vw, 1.5rem);

/* Never overflow */
max-width: 100%; min-width: 0; overflow-wrap: break-word;
```
