# Responsive Layout Patterns — React + Tailwind v4

Verified against tailwindcss.com as of **2026-08-22** (`tailwindcss@4.3.3`). React 19 + TS.
Assumes the `cn` helper from the styling guide. Every pattern is copy-paste and mobile-first.

Two rules underpin all of it:
- **Breakpoints (`md:`) react to the viewport; container queries (`@md:`) react to the parent.**
  Use container queries for anything reusable that lands in columns of different widths.
- **Use `dvh`/`svh`, not `screen`/`vh`**, for full-height layouts on mobile — the dynamic
  viewport units account for collapsing browser chrome and stop the layout from jumping.

---

## 1. App shell — fixed sidebar, fluid content

Sidebar collapses off-canvas on mobile, becomes a fixed column at `lg`.

```tsx
function AppShell({ children }: { children: React.ReactNode }) {
  return (
    <div className="grid min-h-dvh grid-cols-1 lg:grid-cols-[16rem_1fr]">
      <Sidebar />
      <div className="flex min-h-dvh flex-col">
        <Topbar />
        <main className="flex-1 p-4 sm:p-6 lg:p-8">{children}</main>
      </div>
    </div>
  );
}
```

```text
# the grid template does the work: one column on mobile, a fixed 16rem track + fluid 1fr at lg.
# no media-query CSS, no JS — the breakpoint variant swaps the template.
```

## 2. Off-canvas drawer sidebar (mobile) → static (desktop)

The mobile drawer needs one piece of state; desktop ignores it entirely.

```tsx
function Sidebar({ open, onClose }: { open: boolean; onClose: () => void }) {
  return (
    <>
      {/* backdrop — mobile only, only when open */}
      <div
        className={cn(
          'fixed inset-0 z-40 bg-black/50 lg:hidden',
          open ? 'block' : 'hidden',
        )}
        onClick={onClose}
      />

      <aside
        className={cn(
          'fixed inset-y-0 left-0 z-50 w-64 border-r bg-surface',
          'transition-transform duration-200',
          open ? 'translate-x-0' : '-translate-x-full',
          // at lg: pinned in normal flow, always visible
          'lg:static lg:translate-x-0',
        )}
      >
        <Nav />
      </aside>
    </>
  );
}
```

```text
# pattern: transform off-screen on mobile, then neutralize every mobile style at lg:
# lg:static (drop the fixed positioning), lg:translate-x-0 (always on screen).
```

## 3. Sticky header, scrollable body

```tsx
<div className="flex min-h-dvh flex-col">
  <header className="sticky top-0 z-30 border-b bg-surface/80 backdrop-blur">
    <div className="mx-auto flex h-14 max-w-7xl items-center gap-4 px-4">…</div>
  </header>

  <main className="mx-auto w-full max-w-7xl flex-1 px-4 py-6">{children}</main>
</div>
```

```text
# sticky (not fixed) keeps the header in flow so it doesn't overlap content — no top-padding hack.
# bg-surface/80 + backdrop-blur gives the frosted effect; keep an opaque fallback token if needed.
```

---

## 4. Holy grail — header, footer, 3 columns

Stacks vertically on mobile; sidebars flank the content at `lg`. Content stays first in the DOM
(good for a11y / source order) and is reordered visually.

```tsx
<div className="flex min-h-dvh flex-col">
  <header className="border-b p-4">Header</header>

  <div className="mx-auto grid w-full max-w-7xl flex-1 grid-cols-1 gap-6 p-4 lg:grid-cols-[12rem_1fr_16rem]">
    <main className="order-1 lg:order-2">Content</main>
    <nav className="order-2 lg:order-1">Left nav</nav>
    <aside className="order-3 lg:order-3">Right rail</aside>
  </div>

  <footer className="border-t p-4">Footer</footer>
</div>
```

```text
# order-* reorders the visual layout per breakpoint while DOM order stays content-first.
# on mobile everything is one column in reading order; at lg the three tracks line up.
```

## 5. Centered content column (article / docs)

```tsx
<article className="mx-auto w-full max-w-prose px-4 py-10">
  {/* max-w-prose ≈ 65ch — ideal measure for body text */}
</article>

// with a table of contents that appears only when there's room
<div className="mx-auto grid max-w-6xl gap-10 px-4 lg:grid-cols-[1fr_16rem]">
  <article className="max-w-prose">{content}</article>
  <aside className="hidden lg:block">
    <nav className="sticky top-20">{toc}</nav>
  </aside>
</div>
```

---

## 6. Card grids — the three you actually use

```tsx
// A. fixed breakpoints — predictable column counts
<div className="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
  {items.map((i) => <Card key={i.id} {...i} />)}
</div>

// B. auto-fit — fills as many columns as fit, no breakpoints (min 16rem, grow to fill)
<div className="grid grid-cols-[repeat(auto-fit,minmax(16rem,1fr))] gap-6">
  {items.map((i) => <Card key={i.id} {...i} />)}
</div>

// C. auto-fill — like auto-fit but keeps empty tracks (leaves gaps instead of stretching)
<div className="grid grid-cols-[repeat(auto-fill,minmax(16rem,1fr))] gap-6">
  {items.map((i) => <Card key={i.id} {...i} />)}
</div>
```

```text
# auto-fit vs auto-fill: with few items, auto-fit STRETCHES them to fill the row; auto-fill
# leaves phantom empty columns. Want big cards when sparse -> auto-fit. Want a fixed rhythm
# regardless of count -> auto-fill.
```

## 7. Card that reflows by its OWN width (container query)

The card doesn't care about the screen — it responds to whatever column it's dropped into.

```tsx
function MediaCard({ item }: { item: Item }) {
  return (
    <div className="@container">
      <div className="flex flex-col gap-4 @sm:flex-row @sm:items-center">
        <img className="w-full @sm:w-32 @sm:shrink-0" src={item.image} alt="" />
        <div>
          <h3 className="font-medium">{item.title}</h3>
          <p className="text-sm text-gray-500">{item.summary}</p>
        </div>
      </div>
    </div>
  );
}
```

```text
# this same card is correct in a full-width row AND in a narrow sidebar — because @sm: measures
# the .@container parent, not the viewport. breakpoints can't express that.
```

---

## 8. Split / master-detail

```tsx
// list + detail: stacked on mobile (one visible at a time via routing), side-by-side at md
<div className="grid min-h-dvh grid-cols-1 md:grid-cols-[20rem_1fr]">
  <section className="overflow-y-auto border-r">
    <MessageList />
  </section>
  <section className="overflow-y-auto">
    <MessageDetail />
  </section>
</div>
```

```text
# each pane scrolls independently: give the grid a bounded height (min-h-dvh) and overflow-y-auto
# on the panes. Without a height boundary, the whole page scrolls instead of the pane.
```

## 9. Full-height panes that scroll independently

```tsx
// classic dashboard: fixed header, then two scroll regions filling the rest
<div className="grid h-dvh grid-rows-[auto_1fr]">
  <header className="border-b p-4">Header</header>
  <div className="grid min-h-0 grid-cols-[16rem_1fr]">
    <aside className="min-h-0 overflow-y-auto border-r">…</aside>
    <main className="min-h-0 overflow-y-auto p-6">…</main>
  </div>
</div>
```

```text
# THE critical trick: min-h-0 (or min-w-0) on grid/flex children. Grid items default to
# min-height:auto, which refuses to shrink below content and breaks inner overflow scrolling.
# If a nested scroll area "doesn't scroll", a missing min-h-0 is the usual culprit.
```

---

## 10. Common breakpoints for structural shifts

```text
# hide/show by breakpoint
hidden lg:block          # desktop-only (sidebar, TOC)
block lg:hidden          # mobile-only (hamburger, drawer)

# stack -> row
flex flex-col md:flex-row
grid grid-cols-1 md:grid-cols-2

# change container padding with width
px-4 sm:px-6 lg:px-8

# responsive gap / type
gap-3 md:gap-6
text-2xl md:text-3xl lg:text-4xl

# fluid type without breakpoints (clamp) — arbitrary value
text-[clamp(1.5rem,4vw,3rem)]
```

---

## 11. Pitfalls that cause responsive bugs

```text
# - Nested scroll won't scroll -> add min-h-0 / min-w-0 to the flex/grid child (see §9).
# - min-h-screen jumps on mobile -> use min-h-dvh.
# - Long unbreakable text overflows a grid track -> add min-w-0 to the item (and break-words).
# - Fixed header overlaps content -> prefer sticky (stays in flow) over fixed + top padding.
# - Container query does nothing -> the ancestor is missing @container, or you used md: (viewport)
#   where you meant @md: (container).
# - Reordering with order-* but DOM order is wrong for a11y -> keep content first in the DOM,
#   reorder visually; don't rely on order-* for reading/tab sequence semantics.
# - Grid template with named rem tracks not collapsing on mobile -> you set the multi-col template
#   at the base; move it behind a breakpoint (lg:grid-cols-[…]) and default to grid-cols-1.
```

---

## Quick reference

```text
# shells
grid min-h-dvh lg:grid-cols-[16rem_1fr]                     fixed sidebar + fluid content
grid h-dvh grid-rows-[auto_1fr] + inner min-h-0 overflow    header + independent scroll panes
flex min-h-dvh flex-col + flex-1                            sticky-footer column

# drawer sidebar
fixed inset-y-0 -translate-x-full  ->  lg:static lg:translate-x-0

# header
sticky top-0 z-30 bg-surface/80 backdrop-blur

# grids
grid-cols-1 sm:grid-cols-2 lg:grid-cols-3                   fixed responsive columns
grid-cols-[repeat(auto-fit,minmax(16rem,1fr))]             stretch-to-fill auto grid
grid-cols-[repeat(auto-fill,minmax(16rem,1fr))]            fixed-rhythm auto grid

# content
mx-auto max-w-prose px-4                                    readable article column
mx-auto max-w-7xl px-4 sm:px-6 lg:px-8                      app content container

# reorder / visibility
order-2 lg:order-1        hidden lg:block        block lg:hidden

# the fixes you'll reach for
min-h-0 / min-w-0         unblock nested overflow scrolling
min-h-dvh                 mobile-safe full height
@container + @md:         respond to parent width, not viewport
```
