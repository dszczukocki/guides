# Tailwind CSS in React — Layout & Styling

Verified against tailwindcss.com / npm as of **2026-08-22**. Current: **`tailwindcss@4.3.3`**.
Package manager: **pnpm**. Assumes React 19 + Vite + TypeScript.

Tailwind **v4** is CSS-first: no `tailwind.config.js`, no `@tailwind` directives, no `content`
array. Configuration and design tokens live in your CSS via `@theme`. Everything below targets v4.

---

## 1. Setup (Vite + first-party plugin)

```bash
pnpm add tailwindcss @tailwindcss/vite
```

```ts
// vite.config.ts — use the dedicated plugin, not PostCSS
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';

export default defineConfig({
  plugins: [react(), tailwindcss()],
});
```

```css
/* src/index.css — one import replaces the old @tailwind base/components/utilities trio */
@import 'tailwindcss';
```

```ts
// src/main.tsx — the CSS must be imported from the module graph or nothing renders
import './index.css';
```

```text
# common "no styles appear" causes in v4:
# - missing @import "tailwindcss"; in the entry CSS
# - the CSS file is never imported from JS/TS (no module-graph edge -> Vite skips it)
# - classes built from template literals aren't detected (class detection is a static scan)
```

---

## 2. Design tokens — `@theme`

Tokens defined in `@theme` become **both** CSS custom properties and generated utilities. The
namespace prefix decides which utilities are produced (`--color-*` → `bg-*`/`text-*`/`border-*`).

```css
@import 'tailwindcss';

@theme {
  /* colors — wide-gamut oklch is the v4 default */
  --color-brand-50: oklch(0.97 0.02 250);
  --color-brand-500: oklch(0.62 0.18 250);
  --color-brand-900: oklch(0.32 0.1 250);

  /* typography */
  --font-display: 'Satoshi', sans-serif;

  /* custom breakpoint — generates 3xl:* variants */
  --breakpoint-3xl: 120rem;

  /* spacing/easing/etc. all follow the same pattern */
  --ease-snappy: cubic-bezier(0.2, 0, 0, 1);
}
```

```tsx
// tokens are usable as utilities AND as plain CSS variables
<div className="bg-brand-500 text-brand-50 font-display">…</div>
<div style={{ background: 'var(--color-brand-900)' }}>…</div>
```

```text
# @theme vs @theme inline:
# - @theme        -> utilities reference the CSS variable (var(--color-brand-500)) — good for
#                    runtime theming / dark mode, because the variable can change at runtime
# - @theme inline -> the value is baked in at build time; runtime variable swaps DON'T affect it
# Rule of thumb: use plain @theme for anything that changes with dark mode.
```

---

## 3. Composing classes in React

Conditional and merged class names are the one place React + Tailwind needs a helper. Use `clsx`
for conditionals and `tailwind-merge` to resolve conflicts (last wins), wrapped as `cn`.

```bash
pnpm add clsx tailwind-merge
```

```ts
// src/lib/cn.ts
import { clsx, type ClassValue } from 'clsx';
import { twMerge } from 'tailwind-merge';

export function cn(...inputs: ClassValue[]): string {
  return twMerge(clsx(inputs));
}
```

```tsx
// conflicts resolve predictably: the later px-4 wins over px-2
<button className={cn('px-2 py-1 rounded', isLarge && 'px-4 py-2')} />
```

For components with variants, `class-variance-authority` keeps the class logic out of JSX.

```bash
pnpm add class-variance-authority
```

```tsx
import { cva, type VariantProps } from 'class-variance-authority';
import { cn } from '@/lib/cn';

const button = cva(
  'inline-flex items-center justify-center rounded-md font-medium transition-colors',
  {
    variants: {
      intent: {
        primary: 'bg-brand-500 text-white hover:bg-brand-900',
        ghost: 'bg-transparent text-brand-500 hover:bg-brand-50',
      },
      size: {
        sm: 'h-8 px-3 text-sm',
        md: 'h-10 px-4 text-base',
      },
    },
    defaultVariants: { intent: 'primary', size: 'md' },
  },
);

type ButtonProps = React.ComponentPropsWithRef<'button'> &
  VariantProps<typeof button>;

function Button({ intent, size, className, ...rest }: ButtonProps) {
  return <button className={cn(button({ intent, size }), className)} {...rest} />;
}
```

```text
# why cn/cva instead of @apply: v4 discourages @apply for component abstraction. Keep tokens in
# CSS and component logic in JS. @apply also needs @reference in scoped/CSS-module files (see §8).
```

---

## 4. Layout — Flexbox

```tsx
// row with gap, vertically centered, pushed apart
<div className="flex items-center justify-between gap-4">
  <Logo />
  <Nav />
</div>

// column that fills height; footer sticks to bottom via mt-auto on the last child
<div className="flex min-h-dvh flex-col">
  <Header />
  <main className="flex-1">{children}</main>
  <Footer className="mt-auto" />
</div>

// wrap + equal-ish items
<div className="flex flex-wrap gap-3">
  {tags.map((t) => <Tag key={t.id} {...t} />)}
</div>
```

```text
# use min-h-dvh (dynamic viewport height) over min-h-screen on mobile — screen ignores the
# collapsing browser chrome and causes layout jumps. dvh/svh/lvh are first-class in v4.
```

## 5. Layout — Grid

```tsx
// responsive card grid: 1 col on mobile, 2 at md, 4 at xl
<div className="grid grid-cols-1 gap-6 md:grid-cols-2 xl:grid-cols-4">
  {products.map((p) => <ProductCard key={p.id} {...p} />)}
</div>

// auto-fit grid without breakpoints — fills as many columns as fit, min 16rem each
<div className="grid grid-cols-[repeat(auto-fit,minmax(16rem,1fr))] gap-6">
  {items.map((i) => <Cell key={i.id} {...i} />)}
</div>

// app shell: fixed sidebar, fluid content
<div className="grid min-h-dvh grid-cols-[16rem_1fr]">
  <aside className="border-r">…</aside>
  <main className="p-6">…</main>
</div>

// item spanning + placement
<div className="grid grid-cols-3 gap-4">
  <div className="col-span-2">wide</div>
  <div className="row-span-2">tall</div>
</div>
```

## 6. Container & centered content

```tsx
// centered max-width column with responsive gutters
<div className="mx-auto w-full max-w-5xl px-4 sm:px-6 lg:px-8">
  {children}
</div>
```

```text
# v4 note: the `container` utility no longer takes center/padding config in JS. Either compose
# `mx-auto max-w-* px-*` as above (recommended), or customize via @utility (see §8).
```

---

## 7. Responsive, container queries & state

Breakpoint prefixes are min-width and mobile-first. Style the base case, then layer up.

```tsx
<div className="flex flex-col gap-2 md:flex-row md:gap-6">…</div>
```

**Container queries** are built in (no plugin). Style based on the *parent's* width, not the
viewport — the right tool for reusable components dropped into varying layouts.

```tsx
<div className="@container">
  <div className="flex flex-col @md:flex-row @md:items-center">
    {/* switches to row when THIS container is ≥ 28rem, regardless of screen size */}
  </div>
</div>
```

State and structural variants stack:

```tsx
<button className="bg-brand-500 hover:bg-brand-900 focus-visible:ring-2 disabled:opacity-50" />

// style based on group / peer state
<label className="group flex items-center gap-2">
  <input type="checkbox" className="peer" />
  <span className="text-gray-500 peer-checked:text-brand-500">Enable</span>
</label>

// v4 additions worth knowing
<li className="not-first:border-t" />         {/* not-* variant */}
<div className="starting:opacity-0 transition-opacity" />  {/* @starting-style entry anim */}
```

---

## 8. Dark mode (runtime-correct)

Default `dark:` reacts to the OS. For a user toggle, define a class-based variant. To keep
runtime switching working, map raw values in `:root`/`.dark` and reference them from `@theme`
(non-inline) — inline theming bakes values at build time and breaks the toggle.

```css
@import 'tailwindcss';

/* toggle via a .dark class on <html> instead of the OS setting */
@custom-variant dark (&:where(.dark, .dark *));

:root {
  --color-surface: oklch(0.99 0 0);
  --color-text: oklch(0.2 0 0);
}

.dark {
  --color-surface: oklch(0.2 0 0);
  --color-text: oklch(0.95 0 0);
}

@theme {
  /* non-inline: utilities emit var(--color-*), so .dark overrides take effect at runtime */
  --color-surface: var(--color-surface);
  --color-text: var(--color-text);
}
```

```tsx
// toggle handler — no library needed
function toggleTheme() {
  document.documentElement.classList.toggle('dark');
}

// usage reads the same class names in both themes
<div className="bg-surface text-text">…</div>
```

## 8b. Custom utilities (`@utility`) & the `@reference` trap

```css
/* define a reusable utility in CSS (replaces most @apply component classes) */
@utility container-page {
  margin-inline: auto;
  max-width: 80rem;
  padding-inline: 1rem;
}
```

```css
/* CSS Modules / Vue / Svelte scoped blocks can't see your theme — import a reference first,
   or @apply/theme tokens throw "Cannot apply unknown utility class" */
@reference '../index.css';

.card {
  @apply rounded-lg bg-surface p-6 shadow-sm;
}
```

---

## 9. Migration & upgrade defaults that bite

```bash
# automated v3 -> v4 upgrade (moves tailwind.config.js tokens into @theme)
pnpm dlx @tailwindcss/upgrade
```

```text
# v4 default changes that silently alter appearance after upgrade:
# - border color default: gray-200 -> currentColor  (add border-gray-200 where you relied on it)
# - ring default:         3px blue-500 -> 1px currentColor  (use ring-2 ring-blue-500 to restore)
# - *-opacity utilities removed (bg-opacity-50) -> use the slash syntax: bg-black/50
# - @tailwind base/components/utilities removed -> @import "tailwindcss";
# review the upgrade tool's diff by hand — its generated @theme is verbose and worth cleaning up
```

---

## 10. Styling conventions that keep this maintainable

```text
# - Order utilities consistently: layout -> box model -> typography -> visual -> state.
#   Install prettier-plugin-tailwindcss to enforce it automatically (sorts on save).
# - Extract a COMPONENT, not a class string, when markup repeats. Reach for cva for variants.
# - Arbitrary values (w-[327px]) are an escape hatch, not a habit — prefer a theme token.
# - Long className lists are a smell: if a div has 15+ classes AND repeats, it's a component.
# - Keep tokens (colors/spacing/fonts) in @theme; keep conditional logic in cn()/cva in JS.
```

```bash
pnpm add -D prettier prettier-plugin-tailwindcss
```

```json
// .prettierrc — auto-sorts Tailwind classes
{ "plugins": ["prettier-plugin-tailwindcss"] }
```

---

## Quick reference

```text
# setup
@import "tailwindcss";              entry CSS (replaces the 3 @tailwind directives)
@tailwindcss/vite                  first-party Vite plugin (no PostCSS)

# tokens
@theme { --color-x: … }            token -> CSS var + utility
@theme inline { … }                build-time value (breaks runtime dark mode)
@custom-variant dark (…)           class-based dark mode
@utility name { … }                custom utility (replaces @apply component classes)
@reference "…"                     required in CSS Modules/scoped files using @apply

# layout
flex items-center justify-between gap-4        row, centered, spread
flex min-h-dvh flex-col + flex-1               full-height column, fluid main
grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 responsive card grid
grid-cols-[repeat(auto-fit,minmax(16rem,1fr))] breakpoint-free auto grid
mx-auto max-w-5xl px-4 sm:px-6 lg:px-8         centered container

# responsive / state
md: lg: xl:                         min-width breakpoints (mobile-first)
@container + @md:                   container queries (parent width)
hover: focus-visible: disabled:     interaction states
group/peer + group-*/peer-*         style from ancestor/sibling state
bg-black/50                         opacity via slash (bg-opacity-* removed)
```

```bash
# composition libs
clsx + tailwind-merge (as cn)      conditional + conflict-resolved classes
class-variance-authority           typed component variants
prettier-plugin-tailwindcss        class sorting
```
