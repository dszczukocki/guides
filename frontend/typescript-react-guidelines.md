# TypeScript in React — Working Guidelines

Verified against typescriptlang.org / npm as of **2026-08-22** (`typescript@7.0`, `@types/react@19`).
Patterns target React 19 + TS 7. The type-system rules below are stable across TS 6→7 (7.0 is a
faithful Go port with identical checking semantics); version-specific notes are flagged.

Guiding principle: **let inference do the work.** Annotate the boundaries (props, public function
signatures, external data) and let TypeScript infer the middle. Over-annotation is noise.

---

## 1. Setup

```bash
pnpm add -D typescript @types/react@latest @types/react-dom@latest
```

```jsonc
// tsconfig.json — the settings that actually matter for a React app
{
  "compilerOptions": {
    "strict": true,                 // non-negotiable; turns on the whole strict family
    "noUncheckedIndexedAccess": true, // arr[i] is T | undefined — catches real bugs
    "jsx": "react-jsx",             // the modern automatic runtime (no React import needed)
    "moduleResolution": "bundler",  // correct for Vite/modern bundlers
    "verbatimModuleSyntax": true,   // enforces `import type` — cleaner output, faster builds
    "noEmit": true                  // the bundler emits; tsc only type-checks
  }
}
```

```text
# TS 7 / 6 default drift: strict, module: esnext, and target: latest-ES are now ON by default,
# and rootDir defaults to ./ with types defaulting to []. If you're upgrading from 5.x, audit
# tsconfig first. Tooling caveat: TS 7 has no stable programmatic API until 7.1, so some tools
# (Vue/Svelte/Astro language services, older ts-morph) may still pin the 6.0 service. [UNCERTAIN
# whether your specific toolchain has caught up — check its release notes.]
```

---

## 2. Typing props

Prefer `type` for props (unions, intersections, cleaner errors). Reserve `interface` for public
APIs you expect others to extend or declaration-merge.

```tsx
type CardProps = {
  title: string;
  subtitle?: string;              // optional
  onSelect: (id: string) => void; // function props are fully typed
  children: React.ReactNode;      // React 19: children is NOT implicit — declare it
};

function Card({ title, subtitle, onSelect, children }: CardProps) {
  return <section>{/* … */}</section>;
}
```

Extend native element props so your component accepts everything the underlying tag does:

```tsx
type ButtonProps = React.ComponentPropsWithRef<'button'> & {
  intent?: 'primary' | 'ghost';
};

function Button({ intent = 'primary', className, ...rest }: ButtonProps) {
  return <button className={className} {...rest} />;
}
```

```text
# Don't use React.FC. It's discouraged now: it forced implicit children (gone in 19 anyway),
# complicates generics, and adds nothing over a plain typed function. Just type the props arg.
```

## 2b. Model illegal states out of existence

A discriminated union makes bad prop combinations un-representable — the compiler enforces it.

```tsx
type AlertProps =
  | { severity: 'info'; message: string }
  | { severity: 'error'; message: string; onRetry: () => void };
// TS now requires onRetry ONLY when severity is 'error', and narrows in the body:

function Alert(props: AlertProps) {
  if (props.severity === 'error') {
    return <button onClick={props.onRetry}>{props.message}</button>; // onRetry known here
  }
  return <p>{props.message}</p>;
}
```

---

## 3. Typing hooks

`useState` infers from the initial value — annotate only when the type is wider than the initial.

```tsx
const [count, setCount] = useState(0);              // number, inferred
const [user, setUser] = useState<User | null>(null); // annotate: null alone infers `null`
```

`useRef` — React 19 requires an argument. Distinguish the two ref shapes:

```tsx
// DOM ref (read-only handle): initialize with null
const inputRef = useRef<HTMLInputElement>(null);

// mutable instance value you write to: include undefined/the value type
const timerRef = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);
```

`useReducer` — type the state and a discriminated action union; the reducer return type is checked.

```tsx
type State = { count: number; status: 'idle' | 'loading' };
type Action =
  | { type: 'increment' }
  | { type: 'setStatus'; status: State['status'] };

function reducer(state: State, action: Action): State {
  switch (action.type) {
    case 'increment':
      return { ...state, count: state.count + 1 };
    case 'setStatus':
      return { ...state, status: action.status };
  }
}
```

Custom hook — return a tuple `as const` for `[value, setter]` ergonomics, or an object for 3+ values.

```tsx
function useToggle(initial = false) {
  const [on, setOn] = useState(initial);
  const toggle = useCallback(() => setOn((v) => !v), []);
  return [on, toggle] as const; // tuple type, not (boolean | (() => void))[]
}
```

---

## 4. Typing events & handlers

Let the JSX attribute infer the event type — you rarely need to name it inline.

```tsx
<input onChange={(e) => setValue(e.target.value)} /> // e is inferred correctly
```

Name the type only when the handler is defined separately:

```tsx
function handleChange(e: React.ChangeEvent<HTMLInputElement>) {
  setValue(e.target.value);
}

function handleSubmit(e: React.FormEvent<HTMLFormElement>) {
  e.preventDefault();
}

function handleClick(e: React.MouseEvent<HTMLButtonElement>) {
  /* … */
}
```

```text
# quick reference for the common ones:
# React.ChangeEvent<HTMLInputElement | HTMLSelectElement | HTMLTextAreaElement>
# React.FormEvent<HTMLFormElement>
# React.MouseEvent<HTMLButtonElement>
# React.KeyboardEvent<HTMLInputElement>
# React.PointerEvent / React.FocusEvent
```

---

## 5. Typing context

Give context a nullable default and a guard hook, so consumers can't use it outside the provider.

```tsx
type AuthContextValue = {
  user: User | null;
  signIn: (token: string) => void;
};

const AuthContext = createContext<AuthContextValue | null>(null);

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (ctx === null) {
    throw new Error('useAuth must be used within <AuthProvider>');
  }
  return ctx; // narrowed to non-null for every caller
}
```

```tsx
// React 19: <Context> is its own provider
<AuthContext value={value}>{children}</AuthContext>
```

---

## 6. Generic components

A typed generic component keeps `item` and the render callback in sync — no `any` at the call site.

```tsx
type ListProps<T> = {
  items: readonly T[];
  getKey: (item: T) => string;
  renderItem: (item: T) => React.ReactNode;
};

function List<T>({ items, getKey, renderItem }: ListProps<T>) {
  return (
    <ul>
      {items.map((item) => (
        <li key={getKey(item)}>{renderItem(item)}</li>
      ))}
    </ul>
  );
}

// usage — T is inferred as User; item in renderItem is typed
<List
  items={users}
  getKey={(u) => u.id}
  renderItem={(u) => u.name}
/>;
```

---

## 7. Utility types worth reaching for

```ts
Partial<T>            // all props optional (patch objects, updates)
Required<T>           // all props required
Pick<T, 'a' | 'b'>    // subset of keys
Omit<T, 'a'>          // everything except some keys (great for prop passthrough)
Record<K, V>          // { [key in K]: V } — maps/dictionaries
Readonly<T>           // immutable view
NonNullable<T>        // strip null | undefined
ReturnType<typeof f>  // infer a function's return type
Awaited<ReturnType<typeof f>> // unwrap a Promise return
```

Derive prop types from the source of truth instead of duplicating them:

```ts
type User = { id: string; name: string; email: string };
type UserPreview = Pick<User, 'id' | 'name'>;      // stays in sync with User
type UserPatch = Partial<Omit<User, 'id'>>;         // editable fields only

// pull a component's props to wrap or extend it
type InputProps = React.ComponentProps<typeof TextInput>;
```

---

## 8. `satisfies`, `as const`, and narrowing

`satisfies` checks a value against a type **without widening it** — you keep the precise literal
types and still get the constraint checked.

```ts
const routes = {
  home: '/',
  profile: '/profile',
} satisfies Record<string, string>;
// routes.home is the literal '/', not string — autocomplete and narrowing survive
```

`as const` freezes literals — essential for tuples and literal-union sources.

```ts
const SIZES = ['sm', 'md', 'lg'] as const;
type Size = (typeof SIZES)[number]; // 'sm' | 'md' | 'lg' — derived, never duplicated
```

Prefer narrowing over assertions. Use type guards; avoid `as` except at trusted boundaries.

```ts
function isUser(value: unknown): value is User {
  return typeof value === 'object' && value !== null && 'id' in value;
}
```

---

## 9. Typing async data

Type the boundary where untyped data enters (fetch, JSON) — everything downstream infers.

```ts
async function getUser(id: string): Promise<User> {
  const res = await fetch(`/api/users/${id}`);
  if (!res.ok) throw new Error(`Request failed: ${res.status}`);
  return res.json() as Promise<User>; // assertion at the trust boundary
}
```

```text
# fetch/JSON.parse return `any` (JSON.parse) or untyped bodies. For anything crossing a network
# or storage boundary, validate at runtime with a schema library (Zod, Valibot) and INFER the
# type from the schema — a compile-time type alone doesn't guarantee the shape at runtime.
```

```ts
// schema-first: one source of truth for the runtime check AND the type
import { z } from 'zod';

const UserSchema = z.object({ id: z.string(), name: z.string() });
type User = z.infer<typeof UserSchema>;

const user = UserSchema.parse(await res.json()); // throws on bad data; `user` is typed
```

---

## 10. Anti-patterns to avoid

```text
# - `any` silently disables checking and spreads. Use `unknown` + narrowing at boundaries.
# - Type assertions (`as X`) to silence errors — you're overriding the compiler, not fixing it.
#   Legitimate only at trusted edges (validated fetch, DOM lookups you control).
# - `enum` — prefer a const object + `as const` union (no runtime code, better tree-shaking,
#   and TS 7 keeps discouraging runtime-heavy enums). `type Size = (typeof SIZES)[number]`.
# - React.FC — adds nothing, complicates generics; type the props parameter directly.
# - Non-null assertion `foo!` everywhere — each one is an unchecked promise to the compiler.
#   Narrow with a guard or handle the null case.
# - Duplicating types that could be derived (Pick/Omit/ReturnType) — they drift out of sync.
# - Over-annotating inferred values — `const n: number = 0` is noise; let inference work.
# - `object` / `{}` as a type — `{}` means "anything non-nullish", almost never what you want.
```

---

## Quick reference

```tsx
// props
type Props = { title: string; children: React.ReactNode }          // type over interface
React.ComponentPropsWithRef<'button'>                              // extend a native element
React.ComponentProps<typeof Component>                             // borrow another's props
discriminated union                                                // make illegal states unrepresentable

// hooks
useState(0)                          // infer
useState<User | null>(null)          // annotate when wider than initial
useRef<HTMLInputElement>(null)       // DOM ref (19 requires an arg)
useRef<T | undefined>(undefined)     // mutable value ref
return [value, setter] as const      // custom-hook tuple

// events
React.ChangeEvent<HTMLInputElement>  React.FormEvent<HTMLFormElement>
React.MouseEvent<HTMLButtonElement>  React.KeyboardEvent<HTMLInputElement>

// context
createContext<T | null>(null) + a guard hook that throws

// type-level tools
Pick / Omit / Partial / Record / ReturnType / NonNullable
satisfies    // constrain without widening
as const     // freeze literals; derive unions with (typeof X)[number]
value is T   // user-defined type guard (narrow, don't assert)
z.infer<typeof Schema>  // one source of truth for runtime + type
```
