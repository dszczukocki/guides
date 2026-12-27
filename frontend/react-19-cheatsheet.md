# React 19 — Professional Developer Guide

Verified against react.dev / npm as of **2026-08-22**. Stable: **`react@19.2.8`**.
Package manager: **pnpm**. Assumes TypeScript + Vite; framework-specific notes call out Next.

All snippets are written to pass review: readable names, one idea per block, proper formatting.
Where a pattern has a footgun, it's noted — not buried.

---

## 1. Project setup

```bash
# scaffold and install
pnpm create vite my-app --template react-ts
cd my-app && pnpm install

# pin react + react-dom to the same exact version
pnpm add react@19.2.8 react-dom@19.2.8

# lint + types (the hooks plugin now bundles the compiler rules)
pnpm add -D eslint-plugin-react-hooks@latest @types/react@latest @types/react-dom@latest
```

```jsonc
// package.json — force a single React copy (prevents "Invalid hook call")
{
  "pnpm": {
    "overrides": {
      "react": "19.2.8",
      "react-dom": "19.2.8"
    }
  }
}
```

```bash
# fast feedback loop
pnpm exec tsc --noEmit      # typecheck, no build
pnpm exec eslint src        # lint
pnpm why react              # audit for duplicate React copies
```

---

## 2. Components & props

Typed function component. In React 19 `children` is **not** implicit — declare it.

```tsx
type CardProps = {
  title: string;
  children: React.ReactNode;
};

function Card({ title, children }: CardProps) {
  return (
    <section>
      <h2>{title}</h2>
      {children}
    </section>
  );
}
```

Model mutually-exclusive props as a discriminated union so illegal combinations don't compile.

```tsx
type ButtonProps =
  | { variant: 'link'; href: string; label: string }
  | { variant: 'action'; onClick: () => void; label: string };

function Button(props: ButtonProps) {
  if (props.variant === 'link') {
    return <a href={props.href}>{props.label}</a>;
  }
  return <button onClick={props.onClick}>{props.label}</button>;
}
```

### `ref` as a prop (React 19 — no `forwardRef`)

```tsx
type TextInputProps = React.ComponentPropsWithRef<'input'>;

function TextInput({ ref, ...rest }: TextInputProps) {
  return <input ref={ref} {...rest} />;
}
```

`forwardRef` still works but is documented as heading for deprecation. A ref callback may now
return a cleanup function:

```tsx
function AutoWidth() {
  return (
    <div
      ref={(node) => {
        if (!node) return;

        const observer = new ResizeObserver(handleResize);
        observer.observe(node);

        return () => observer.disconnect(); // runs on unmount (React 19)
      }}
    />
  );
}
```

---

## 3. State

**Derive, don't duplicate.** Anything computable from existing state/props is computed in render.

```tsx
// good — single source of truth
const fullName = `${firstName} ${lastName}`;

// avoid — a second state that can drift, kept in sync by an effect
```

**Reset state with `key`, not an effect.** Changing the key remounts the subtree fresh.

```tsx
<UserProfile key={userId} userId={userId} />
```

Typed reducer for grouped transitions:

```tsx
type CounterAction =
  | { type: 'increment' }
  | { type: 'set'; value: number };

function counterReducer(count: number, action: CounterAction): number {
  switch (action.type) {
    case 'increment':
      return count + 1;
    case 'set':
      return action.value;
  }
}

const [count, dispatch] = useReducer(counterReducer, 0);
```

Lazy initializer so expensive setup runs once, not every render:

```tsx
const [client] = useState(() => createApiClient());
```

---

## 4. Effects — only for synchronizing with external systems

A real effect subscribes to something outside React and cleans up after itself.

```tsx
useEffect(() => {
  const connection = createConnection(roomId);
  connection.open();

  return () => connection.close();
}, [roomId]);
```

`useEffectEvent` (19.2) lets an effect read the latest props/state without listing them as
dependencies — so it doesn't re-subscribe when unrelated values change.

```tsx
function ChatRoom({ roomId, theme }: { roomId: string; theme: Theme }) {
  const onMessage = useEffectEvent((message: string) => {
    showToast(message, theme); // always sees the current theme
  });

  useEffect(() => {
    const connection = createConnection(roomId);
    connection.on('message', onMessage);
    connection.open();

    return () => connection.close();
  }, [roomId]); // theme is intentionally not a dependency
}
```

Requires `eslint-plugin-react-hooks@latest` so the linter stops adding it to the dependency array.

**Not effects:** transforming data for render, handling user events, resetting state on a prop
change (use `key`), and data fetching a framework loader or query library should own.

---

## 5. Forms & mutations with Actions

`useActionState` gives you result, pending, and error state with no manual `useState`.

```tsx
function SignupForm() {
  const [error, submitAction, isPending] = useActionState(
    async (_previousError: string | null, formData: FormData) => {
      try {
        await createAccount(formData.get('email') as string);
        return null;
      } catch (err) {
        return (err as Error).message; // becomes the next `error`
      }
    },
    null,
  );

  return (
    <form action={submitAction}>
      <input name="email" type="email" required />
      <button disabled={isPending}>
        {isPending ? 'Creating…' : 'Sign up'}
      </button>
      {error && <p role="alert">{error}</p>}
    </form>
  );
}
```

`useFormStatus` reads the enclosing form's state from a child — no prop drilling. It must be
rendered inside the `<form>`.

```tsx
function SubmitButton() {
  const { pending } = useFormStatus();
  return <button disabled={pending}>Save</button>;
}
```

`useOptimistic` renders the expected result immediately and reverts automatically if the action
throws.

```tsx
function TodoList({ todos }: { todos: Todo[] }) {
  const [optimisticTodos, addOptimisticTodo] = useOptimistic(
    todos,
    (current, newTodo: Todo) => [...current, { ...newTodo, pending: true }],
  );

  async function addTodo(formData: FormData) {
    const todo: Todo = {
      id: crypto.randomUUID(),
      text: formData.get('text') as string,
    };

    addOptimisticTodo(todo); // instant UI
    await persistTodo(todo); // reverts on throw
  }

  return (
    <form action={addTodo}>
      {optimisticTodos.map((todo) => (
        <TodoRow key={todo.id} todo={todo} />
      ))}
    </form>
  );
}
```

---

## 6. Async data & Suspense

`use()` reads a promise and suspends. The promise must be created **outside** render (or cached),
otherwise it's a new promise each render and Suspense never settles.

```tsx
// created once, outside the component body
const userPromise = fetchUser(userId);

function UserName() {
  const user = use(userPromise);
  return <span>{user.name}</span>;
}
```

```tsx
<ErrorBoundary fallback={<LoadError />}>
  <Suspense fallback={<Spinner />}>
    <UserName />
  </Suspense>
</ErrorBoundary>
```

`use()` is also allowed after an early return, unlike other hooks:

```tsx
function Comments({ postId }: { postId: string | null }) {
  if (!postId) return null;

  const comments = use(getCommentsPromise(postId));
  return <CommentList comments={comments} />;
}
```

**In practice:** `use()` needs a stable promise cache. Day to day, get that cache from your
framework (Next) or a data library (TanStack Query, SWR) rather than caching promises by hand.
`use()` is cleanest for context and framework-provided promises.

---

## 7. Responsiveness — transitions

Mark a slow update as interruptible so input stays responsive.

```tsx
const [isPending, startTransition] = useTransition();

function handleSearch(query: string) {
  setQuery(query); // urgent — keeps the input in sync

  startTransition(() => {
    setResults(search(query)); // interruptible
  });
}
```

Render the previous value while the next one computes:

```tsx
const deferredQuery = useDeferredValue(query);
```

React 19 supports async transitions — pending stays true until the awaited work settles:

```tsx
startTransition(async () => {
  await saveDraft();
  setSaved(true);
});
```

---

## 8. Rendering essentials

```tsx
// stable key from data identity (never the array index for reorderable lists)
{items.map((item) => (
  <Row key={item.id} {...item} />
))}
```

```tsx
// guard numeric conditions — `count && …` renders "0" when count is 0
{count > 0 && <Badge count={count} />}
{items.length > 0 ? <List items={items} /> : <EmptyState />}
```

```tsx
// render outside the DOM parent (modals, tooltips)
createPortal(<Modal />, document.body);
```

```tsx
// document metadata hoists to <head> automatically — place it where it's relevant
function ArticlePage({ post }: { post: Post }) {
  return (
    <article>
      <title>{post.title}</title>
      <meta name="description" content={post.excerpt} />
      {/* … */}
    </article>
  );
}
```

```tsx
// code splitting
const Settings = lazy(() => import('./Settings'));

<Suspense fallback={<Spinner />}>
  <Settings />
</Suspense>
```

### Error boundary

Still class-only in core. Most teams wrap `react-error-boundary` for a hook-friendly API + reset.

```tsx
type Props = { fallback: React.ReactNode; children: React.ReactNode };
type State = { hasError: boolean };

class ErrorBoundary extends React.Component<Props, State> {
  state: State = { hasError: false };

  static getDerivedStateFromError(): State {
    return { hasError: true };
  }

  componentDidCatch(error: Error, info: React.ErrorInfo) {
    reportError(error, info);
  }

  render() {
    return this.state.hasError ? this.props.fallback : this.props.children;
  }
}
```

---

## 9. Custom hooks

Debounced value:

```tsx
function useDebouncedValue<T>(value: T, delayMs = 300): T {
  const [debounced, setDebounced] = useState(value);

  useEffect(() => {
    const timeout = setTimeout(() => setDebounced(value), delayMs);
    return () => clearTimeout(timeout);
  }, [value, delayMs]);

  return debounced;
}
```

Previous value (note: `useRef` now requires an argument in React 19):

```tsx
function usePrevious<T>(value: T): T | undefined {
  const ref = useRef<T | undefined>(undefined);

  useEffect(() => {
    ref.current = value;
  });

  return ref.current;
}
```

SSR-safe external store subscription — `useSyncExternalStore` is the correct primitive here:

```tsx
function subscribeToOnlineStatus(callback: () => void) {
  window.addEventListener('online', callback);
  window.addEventListener('offline', callback);

  return () => {
    window.removeEventListener('online', callback);
    window.removeEventListener('offline', callback);
  };
}

function useOnlineStatus(): boolean {
  return useSyncExternalStore(
    subscribeToOnlineStatus,
    () => navigator.onLine, // client snapshot
    () => true, // server snapshot
  );
}
```

Media query, same pattern:

```tsx
function useMediaQuery(query: string): boolean {
  const mediaQuery = useMemo(() => window.matchMedia(query), [query]);

  const subscribe = useCallback(
    (callback: () => void) => {
      mediaQuery.addEventListener('change', callback);
      return () => mediaQuery.removeEventListener('change', callback);
    },
    [mediaQuery],
  );

  return useSyncExternalStore(
    subscribe,
    () => mediaQuery.matches,
    () => false,
  );
}
```

---

## 10. Performance & the React Compiler

The compiler (stable since 2025-10) automates memoization. Add it, verify, then remove the
manual `useMemo` / `useCallback` / `React.memo` it makes redundant — one change at a time so any
regression is attributable.

```bash
pnpm add -D --save-exact babel-plugin-react-compiler@latest
```

```js
// babel.config.js — the compiler must run FIRST in the plugin chain
module.exports = {
  plugins: [
    'babel-plugin-react-compiler',
    // ...other plugins
  ],
};
```

Verification and guardrails:

```text
# React DevTools shows a "Memo ✨" badge on compiled components.
# Silent failure mode: a component that breaks the Rules of React is SKIPPED, not errored.
# Run the lint rules in CI (eslint-plugin-react-hooks@latest recommended preset) and fix them
# before trusting the compiler. Opt one component out while fixing it with the "use no memo"
# directive at the top of the function.
```

```text
# DRIFT: @vitejs/plugin-react@6 removed the inline `react({ babel: {...} })` option and Vite 8
# switched to oxc. The old inline pattern silently no-ops — wire the compiler through the
# plugin's current hook (or vite-plugin-babel) and confirm via the Memo badge.
```

Keep `StrictMode` on — it double-invokes render and effects in development to surface impurity:

```tsx
<StrictMode>
  <App />
</StrictMode>
```

Profiling (19.2): Chrome DevTools → Performance → record. The **Scheduler** track shows update
priority (blocking vs transition); the **Components** track shows what rendered and why.

---

## Quick reference

```tsx
useActionState(fn, initial)     // [state, action, isPending] — form mutations
useFormStatus()                 // { pending } — read enclosing <form>, from a child
useOptimistic(state, updater)   // instant UI, auto-revert on throw
use(promiseOrContext)           // read + suspend; promise must be cached
useEffectEvent(fn)              // latest props/state, excluded from deps (19.2)
useTransition()                 // [isPending, startTransition] — interruptible updates
useDeferredValue(value)         // render previous while next computes
useSyncExternalStore(sub, get)  // subscribe to an external store, SSR-safe
```

```text
ref as prop      function Component({ ref }) {}   // forwardRef deprecating
key={id}         remount to reset state; stable list identity
"use no memo"    opt one component out of the compiler
```

```bash
pnpm why react              # find duplicate React copies
pnpm exec tsc --noEmit      # typecheck only
pnpm dlx codemod@latest …   # run a codemod without installing it
```
