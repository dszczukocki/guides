# Python 3 Algorithms and Data Structures

Dec 24, 2026

Idiomatic, production-style algorithms and data structures in Python 3.15: what the built-ins cost, which structure to pick, and the standard patterns (two pointers, heaps, graphs, DP) written with the standard library. Measured costs live in the Python 3 Performance guide (§8). Outputs in comments were observed on CPython 3.15.3.

## Contents

- [1. Complexity cheat sheet for built-ins](#1-complexity-cheat-sheet-for-built-ins)
- [2. Choosing the structure](#2-choosing-the-structure)
- [3. Arrays, two pointers, sliding window](#3-arrays-two-pointers-sliding-window)
- [4. Hashing patterns](#4-hashing-patterns)
- [5. Sorting](#5-sorting)
- [6. Binary search](#6-binary-search)
- [7. Heaps and priority queues](#7-heaps-and-priority-queues)
- [8. Stacks, queues, monotonic stack](#8-stacks-queues-monotonic-stack)
- [9. LRU cache and trees](#9-lru-cache-and-trees)
- [10. Graphs](#10-graphs)
- [11. Dynamic programming](#11-dynamic-programming)
- [12. Greedy algorithms](#12-greedy-algorithms)
- [13. Strings](#13-strings)
- [14. Randomized and streaming](#14-randomized-and-streaming)
- [15. Bit tricks](#15-bit-tricks)
- [16. Testing algorithms](#16-testing-algorithms)
- [17. Performance notes](#17-performance-notes)
- [18. Pattern quick reference](#18-pattern-quick-reference)
- [19. Cheat sheet](#19-cheat-sheet)

## 1. Complexity cheat sheet for built-ins

| Operation | Cost | Note |
|---|---|---|
| `list[i]`, `list.append`, `list.pop()` | O(1) | append is amortized (over-allocation) |
| `list.insert(0, x)`, `list.pop(0)`, `del l[0]` | O(n) | shifts every element; use `deque` |
| `x in list`, `list.index`, `list.remove` | O(n) | linear scan with `==` |
| `x in set`, `x in dict`, `d[k]`, `d[k] = v` | O(1) avg | needs hashable keys; O(n) worst case on collisions |
| `deque.append/appendleft/pop/popleft` | O(1) | `deque[i]` is O(n) in the middle |
| `heapq.heappush/heappop` | O(log n) | `heapify` is O(n) |
| `bisect.bisect*` | O(log n) | `insort` is O(n): the insert shifts |
| `sorted`, `list.sort` | O(n log n) | O(n) on already sorted input (Timsort) |
| `s[i:j]`, `list[i:j]`, `s + t` | O(k) | copies |
| `s in text`, `str.find` | O(n·m) worst, fast in practice | two-way algorithm since 3.10 |
| `"".join(parts)` | O(total) | `+=` in a loop is O(n²) risk |
| `min/max/sum`, `list.count`, `list.copy` | O(n) | |

Rule of thumb: `x in list` inside a loop is an accidental O(n²); build a `set` once (*measured* on 100k items: worst-case `in list` ~750 µs vs `in set` ~30 ns, Python 3 Performance guide §8).

## 2. Choosing the structure

| Need | Use | Why |
|---|---|---|
| Ordered sequence, index access | `list` | contiguous, O(1) index |
| FIFO queue, sliding window, deque of last N | `collections.deque` (`maxlen=`) | O(1) both ends |
| Membership, dedupe, set algebra | `set` / `frozenset` | O(1) average |
| Key to value, insertion-ordered | `dict` | ordered since 3.7 |
| Counting / grouping | `Counter` / `defaultdict(list)` | no key-exists checks |
| Smallest/largest first, top-k | `heapq` | O(log n) push/pop |
| Sorted order with range queries | sorted `list` + `bisect` | O(log n) lookup |
| LRU / ordered eviction | `OrderedDict` | §9 |
| Prefix lookup | trie (§9) | O(len(prefix)) |
| Connectivity, merging groups | union-find (§10) | near-O(1) |
| Immutable record with a hashable key | `tuple`, frozen dataclass, `frozendict` | usable in sets/dict keys |

There is no built-in balanced tree or sorted container. For a mutable sorted structure with many inserts, use a third-party package (`sortedcontainers`); for read-mostly data, sort once and `bisect`.

## 3. Arrays, two pointers, sliding window

Two pointers on sorted input: O(n) time, O(1) extra space.

```python
def pair_with_sum(prices: list[int], target: int) -> tuple[int, int] | None:
    """Two prices (sorted ascending) summing to target, e.g. a gift-card bundle."""
    lo, hi = 0, len(prices) - 1
    while lo < hi:
        s = prices[lo] + prices[hi]
        if s == target:
            return prices[lo], prices[hi]
        if s < target:
            lo += 1
        else:
            hi -= 1
    return None

print(pair_with_sum([5, 9, 14, 20, 31], 34))       # (14, 20)
```

Fixed-size sliding window: keep a running sum instead of re-summing.

```python
from collections.abc import Sequence

def best_window(revenue: Sequence[int], k: int) -> tuple[int, int]:
    """Start index and total of the best k consecutive days."""
    window = sum(revenue[:k])
    best, best_start = window, 0
    for i in range(k, len(revenue)):
        window += revenue[i] - revenue[i - k]      # add right, drop left
        if window > best:
            best, best_start = window, i - k + 1
    return best_start, best

print(best_window([3, 8, 2, 9, 9, 1, 4], 3))       # (2, 20)
```

Time-based window with a deque: a sliding-window rate limiter.

```python
import time
from collections import deque
from collections.abc import Callable

class SlidingWindowLimiter:
    def __init__(self, limit: int, window_s: float,
                 clock: Callable[[], float] = time.monotonic) -> None:
        self.limit, self.window_s, self.clock = limit, window_s, clock
        self._hits: deque[float] = deque()

    def allow(self) -> bool:
        now = self.clock()
        while self._hits and self._hits[0] <= now - self.window_s:
            self._hits.popleft()                   # expire old hits, O(1) each
        if len(self._hits) >= self.limit:
            return False
        self._hits.append(now)
        return True

t = 0.0
limiter = SlidingWindowLimiter(2, 10.0, clock=lambda: t)   # injected clock: testable
results = []
for t in (0.0, 1.0, 2.0, 11.5):
    results.append(limiter.allow())
print(results)                                     # [True, True, False, True]
```

## 4. Hashing patterns

```python
from collections import Counter, defaultdict

# Counting
log = ["GET /a", "GET /b", "POST /a", "GET /a"]
print(Counter(log).most_common(1))                 # [('GET /a', 2)]

# Grouping
by_method: defaultdict[str, list[str]] = defaultdict(list)
for line in log:
    method, path = line.split()
    by_method[method].append(path)
print(dict(by_method))                             # {'GET': ['/a', '/b', '/a'], 'POST': ['/a']}
```

Canonical keys: map "equivalent" items to the same hashable fingerprint.

```python
from collections import defaultdict

def group_anagrams(words: list[str]) -> list[list[str]]:
    groups: defaultdict[str, list[str]] = defaultdict(list)
    for w in words:
        groups["".join(sorted(w))].append(w)       # O(k log k) per word
    return list(groups.values())

print(group_anagrams(["listen", "silent", "enlist", "google", "gogole"]))
# [['listen', 'silent', 'enlist'], ['google', 'gogole']]
```

`dict` is unhashable, so it can't be a key. Python 3.15 has a built-in immutable, hashable `frozendict`, which fixes that:

```python
# frozendict is a built-in in 3.15: memoise per config without serialising it
cache: dict[frozendict[str, int], str] = {}
cfg = {"retries": 3, "timeout": 30}
key = frozendict(cfg)
cache[key] = "client-1"
print(cache[frozendict(retries=3, timeout=30)])    # client-1  (equal content, equal hash)
```

Before 3.15: `frozenset(d.items())`. Values must themselves be hashable.

## 5. Sorting

`sorted` and `list.sort` are stable Timsort: equal keys keep input order, and nearly-sorted input costs close to O(n). Always sort with `key=` (called once per element), never a comparison function.

```python
from dataclasses import dataclass
from operator import attrgetter, itemgetter

@dataclass(slots=True)
class Job:
    name: str
    priority: int
    duration: int

jobs = [Job("etl", 2, 30), Job("backup", 1, 90), Job("report", 2, 10), Job("sync", 1, 5)]

# Multi-key: priority ascending, then shortest first
by_pri = sorted(jobs, key=attrgetter("priority", "duration"))
print([j.name for j in by_pri])                    # ['sync', 'backup', 'report', 'etl']

# Mixed directions: negate the numeric key (or sort twice, minor key first: stable)
print([j.name for j in sorted(jobs, key=lambda j: (j.priority, -j.duration))])
# ['backup', 'sync', 'etl', 'report']

rows = [("eu", 5), ("us", 9), ("ap", 5)]
print(sorted(rows, key=itemgetter(1, 0)))          # [('ap', 5), ('eu', 5), ('us', 9)]
```

`cmp_to_key` is for legacy comparators or irreducibly pairwise rules:

```python
from functools import cmp_to_key

def largest_number(nums: list[int]) -> str:
    """Arrange numbers to form the largest concatenation."""
    def cmp(a: str, b: str) -> int:
        return (b + a > a + b) - (b + a < a + b)   # a first if a+b is larger
    strs = sorted(map(str, nums), key=cmp_to_key(cmp))
    return "".join(strs).lstrip("0") or "0"

print(largest_number([3, 30, 34, 5, 9]))           # 9534330
```

`heapq.nsmallest(k, it, key=)` / `nlargest` beat a full sort when k is small (§7). `sorted(..., key=...)` on a mixed-type column raises `TypeError`; normalise first.

## 6. Binary search

`bisect` works on any sorted sequence and, since 3.10, accepts `key=` (applied to the elements, not to `x`).

```python
from bisect import bisect_right
from dataclasses import dataclass

@dataclass(slots=True, frozen=True)
class Release:
    version: tuple[int, int, int]
    date: str

releases = [Release((3, 12, 0), "2023-10"), Release((3, 13, 0), "2024-10"),
            Release((3, 14, 0), "2025-10"), Release((3, 15, 0), "2026-10")]

i = bisect_right(releases, (3, 13, 5), key=lambda r: r.version)
print(releases[i - 1].date)                        # 2024-10: latest release <= 3.13.5
```

Binary search on the answer: if feasibility is monotonic (bigger capacity never hurts), search the value space.

```python
def min_capacity(weights: list[int], days: int) -> int:
    """Smallest truck capacity that ships all packages, in order, within `days`."""
    def feasible(cap: int) -> bool:
        used, load = 1, 0
        for w in weights:
            if load + w > cap:
                used, load = used + 1, 0
            load += w
        return used <= days

    lo, hi = max(weights), sum(weights)            # answer is in [heaviest, total]
    while lo < hi:
        mid = (lo + hi) // 2
        if feasible(mid):
            hi = mid
        else:
            lo = mid + 1
    return lo

print(min_capacity([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], 5))   # 15
```

## 7. Heaps and priority queues

`heapq` is a min-heap on a plain list. Python 3.14+ also ships max-heap functions.

```python
import heapq

h = [5, 1, 8, 3]
heapq.heapify_max(h)                               # heapify_max / heappush_max / heappop_max exist on 3.15.3
heapq.heappush_max(h, 9)
print(heapq.heappop_max(h))                        # 9
```

Top-k: `nlargest`/`nsmallest` for in-memory data; for a stream, keep a bounded min-heap (O(n log k) time, O(k) memory).

```python
import heapq
from collections.abc import Iterable

def top_k_stream[T](items: Iterable[tuple[float, T]], k: int) -> list[tuple[float, T]]:
    heap: list[tuple[float, T]] = []
    for entry in items:
        if len(heap) < k:
            heapq.heappush(heap, entry)
        elif entry[0] > heap[0][0]:
            heapq.heapreplace(heap, entry)         # pop min + push in one pass
    return sorted(heap, reverse=True)

pairs = [(3.1, "a"), (9.4, "b"), (1.2, "c"), (7.7, "d"), (5.0, "e")]
print(top_k_stream(pairs, 2))                      # [(9.4, 'b'), (7.7, 'd')]
print(heapq.nlargest(2, pairs, key=lambda p: p[0]))   # same
```

Merge sorted streams lazily (log files, shards, sorted DB cursors): memory is O(number of streams).

```python
import heapq

shard_a = [(1, "a:login"), (5, "a:click"), (9, "a:logout")]
shard_b = [(2, "b:login"), (3, "b:view"), (10, "b:logout")]
shard_c = [(4, "c:login")]

merged = heapq.merge(shard_a, shard_b, shard_c, key=lambda e: e[0])
print([name for _, name in merged])
# ['a:login', 'b:login', 'b:view', 'c:login', 'a:click', 'a:logout', 'b:logout']
```

Task scheduler with a priority queue: tuples compare lexicographically, so add a monotonically increasing tie-breaker; otherwise equal priorities fall through to comparing payloads (`TypeError` for uncomparable ones).

```python
import heapq
import itertools
from dataclasses import dataclass, field

@dataclass(slots=True)
class Scheduler[T]:
    _heap: list[tuple[int, int, T]] = field(default_factory=list)
    _seq: itertools.count = field(default_factory=itertools.count)

    def push(self, priority: int, task: T) -> None:
        heapq.heappush(self._heap, (priority, next(self._seq), task))   # FIFO among equals

    def pop(self) -> T:
        return heapq.heappop(self._heap)[2]

s: Scheduler[dict[str, str]] = Scheduler()
for prio, job in [(2, "email"), (1, "billing"), (2, "report")]:
    s.push(prio, {"job": job})                     # dicts are not orderable; tie-breaker saves us
print([s.pop()["job"] for _ in range(3)])          # ['billing', 'email', 'report']
```

The stdlib has no decrease-key: push a new entry and skip stale ones on pop (lazy deletion, used in Dijkstra §10). `queue.PriorityQueue` is the same heap with locks; use it only across threads.

## 8. Stacks, queues, monotonic stack

A bounded `deque(maxlen=n)` keeps the last N events and drops the oldest automatically.

Monotonic stack: each element is pushed and popped at most once, so O(n). Keep the stack ordered to find the "next greater" thing.

```python
def next_warmer_day(temps: list[int]) -> list[int]:
    """Days to wait until a warmer temperature (0 if never)."""
    wait = [0] * len(temps)
    stack: list[int] = []                          # indices with decreasing temps
    for i, t in enumerate(temps):
        while stack and temps[stack[-1]] < t:
            j = stack.pop()
            wait[j] = i - j
        stack.append(i)
    return wait

def stock_span(prices: list[int]) -> list[int]:
    """Consecutive days up to today with price <= today's."""
    span: list[int] = []
    stack: list[int] = []
    for i, p in enumerate(prices):
        while stack and prices[stack[-1]] <= p:
            stack.pop()
        span.append(i - stack[-1] if stack else i + 1)
        stack.append(i)
    return span

print(next_warmer_day([73, 74, 75, 71, 69, 72, 76, 73]))   # [1, 1, 4, 2, 1, 1, 0, 0]
print(stock_span([100, 80, 60, 70, 60, 75, 85]))           # [1, 1, 1, 2, 1, 4, 6]
```

## 9. LRU cache and trees

Plain `dict` keeps insertion order and `OrderedDict` adds `move_to_end` and `popitem(last=False)`: an O(1) LRU in a few lines. For caching function results, prefer `functools.lru_cache` (§11).

```python
from collections import OrderedDict

class LRUCache[K, V]:
    def __init__(self, capacity: int) -> None:
        if capacity < 1:
            raise ValueError("capacity must be >= 1")
        self.capacity = capacity
        self._data: OrderedDict[K, V] = OrderedDict()

    def get(self, key: K) -> V | None:
        if key not in self._data:
            return None
        self._data.move_to_end(key)                # mark most recently used
        return self._data[key]

    def put(self, key: K, value: V) -> None:
        self._data[key] = value
        self._data.move_to_end(key)
        if len(self._data) > self.capacity:
            self._data.popitem(last=False)         # evict least recently used

cache: LRUCache[str, bytes] = LRUCache(2)
cache.put("/a", b"A"); cache.put("/b", b"B")
cache.get("/a")                                    # /a is now most recent
cache.put("/c", b"C")                              # evicts /b
print(cache.get("/b"), cache.get("/a"))            # None b'A'
```

Binary trees: dataclasses with `slots=True`. Iterative traversals avoid the recursion limit on degenerate (list-like) trees.

```python
from collections.abc import Iterator
from dataclasses import dataclass

@dataclass(slots=True)
class Node[T]:
    val: T
    left: Node[T] | None = None                    # no quotes needed: annotations are deferred (3.14+)
    right: Node[T] | None = None

def inorder[T](root: Node[T] | None) -> Iterator[T]:
    stack: list[Node[T]] = []
    cur = root
    while stack or cur:
        while cur:                                 # go left as far as possible
            stack.append(cur)
            cur = cur.left
        cur = stack.pop()
        yield cur.val
        cur = cur.right

root = Node(50, Node(30, Node(20), Node(40)), Node(70, Node(60), Node(80)))
print(list(inorder(root)))                         # [20, 30, 40, 50, 60, 70, 80]
```

(For typed ordered values, bound `T` with `SupportsLessThan`; see the Python 3 Type Hints Guide.) The recursive form `inorder(n.left) ... yield from` is shorter but fails past ~1000 depth (§17).

Trie for autocomplete: prefix lookup costs O(len(prefix) + results), independent of dictionary size.

```python
from dataclasses import dataclass, field

@dataclass(slots=True)
class TrieNode:
    children: dict[str, TrieNode] = field(default_factory=dict)
    terminal: bool = False

class Trie:
    def __init__(self) -> None:
        self._root = TrieNode()

    def add(self, word: str) -> None:
        node = self._root
        for ch in word:
            node = node.children.setdefault(ch, TrieNode())
        node.terminal = True

    def complete(self, prefix: str, limit: int = 5) -> list[str]:
        node = self._root
        for ch in prefix:
            if (nxt := node.children.get(ch)) is None:
                return []
            node = nxt
        out: list[str] = []
        stack = [(node, prefix)]
        while stack and len(out) < limit:
            n, acc = stack.pop()
            if n.terminal:
                out.append(acc)
            for ch in sorted(n.children, reverse=True):    # reverse so pops come alphabetical
                stack.append((n.children[ch], acc + ch))
        return out

t = Trie()
for w in ["car", "card", "care", "cat", "dog", "cart"]:
    t.add(w)
print(t.complete("car"))                           # ['car', 'card', 'care', 'cart']
print(t.complete("x"))                             # []
```

On a static sorted list, `bisect_left(words, p)` plus a `startswith` check is often enough.

## 10. Graphs

Adjacency `dict[node, list[(neighbour, weight)]]` is the default representation. Generic node type with a PEP 695 bound.

BFS gives the shortest path in an unweighted graph (fewest hops):

```python
from collections import deque
from collections.abc import Hashable, Mapping, Sequence

type Graph[N] = Mapping[N, Sequence[N]]

def shortest_path[N: Hashable](g: Graph[N], src: N, dst: N) -> list[N] | None:
    prev: dict[N, N | None] = {src: None}          # doubles as the visited set
    q = deque([src])
    while q:
        node = q.popleft()
        if node == dst:
            path = [node]
            while (p := prev[path[-1]]) is not None:
                path.append(p)
            return path[::-1]
        for nb in g.get(node, ()):
            if nb not in prev:
                prev[nb] = node
                q.append(nb)
    return None

metro = {"A": ["B", "C"], "B": ["D"], "C": ["D", "E"], "D": ["F"], "E": ["F"], "F": []}
print(shortest_path(metro, "A", "F"))              # ['A', 'B', 'D', 'F']
print(shortest_path(metro, "F", "A"))              # None
```

Dijkstra with lazy deletion (non-negative weights): O((V + E) log V).

```python
import heapq
from collections.abc import Hashable, Mapping, Sequence

def dijkstra[N: Hashable](
    g: Mapping[N, Sequence[tuple[N, float]]], src: N, dst: N
) -> tuple[float, list[N]] | None:
    dist: dict[N, float] = {src: 0.0}
    prev: dict[N, N] = {}
    pq: list[tuple[float, int, N]] = [(0.0, 0, src)]
    tie = 1                                        # avoids comparing nodes of unorderable types
    while pq:
        d, _, u = heapq.heappop(pq)
        if d > dist.get(u, float("inf")):
            continue                               # stale entry: a shorter path was found
        if u == dst:
            path = [u]
            while path[-1] != src:
                path.append(prev[path[-1]])
            return d, path[::-1]
        for v, w in g.get(u, ()):
            nd = d + w
            if nd < dist.get(v, float("inf")):
                dist[v], prev[v] = nd, u
                heapq.heappush(pq, (nd, tie, v))
                tie += 1
    return None

roads = {
    "depot": [("A", 7.0), ("B", 2.0)],
    "A": [("C", 1.0)],
    "B": [("A", 3.0), ("C", 8.0)],
    "C": [],
}
print(dijkstra(roads, "depot", "C"))               # (6.0, ['depot', 'B', 'A', 'C'])
```

Topological order and cycle detection: use the stdlib `graphlib` (input maps node to its predecessors).

```python
from graphlib import CycleError, TopologicalSorter

deps = {
    "deploy": {"test", "build"},
    "test": {"build"},
    "build": {"lint", "codegen"},
    "lint": set(),
    "codegen": set(),
}
print(list(TopologicalSorter(deps).static_order()))
# ['lint', 'codegen', 'build', 'test', 'deploy']  (lint/codegen order varies: set iteration)

try:
    tuple(TopologicalSorter({"a": {"b"}, "b": {"c"}, "c": {"a"}}).static_order())
except CycleError as exc:
    print("cycle:", exc.args[1])                   # cycle: ['a', 'c', 'b', 'a'] (exact rotation may vary)
```

Union-find (disjoint set) with path compression and union by size: connected components and Kruskal's minimum spanning tree.

```python
from collections.abc import Hashable

class DisjointSet[T: Hashable]:
    def __init__(self) -> None:
        self._parent: dict[T, T] = {}
        self._size: dict[T, int] = {}
        self.components = 0

    def find(self, x: T) -> T:
        if x not in self._parent:
            self._parent[x], self._size[x] = x, 1
            self.components += 1
        root = x
        while self._parent[root] != root:
            root = self._parent[root]
        while self._parent[x] != root:             # path compression (iterative)
            self._parent[x], x = root, self._parent[x]
        return root

    def union(self, a: T, b: T) -> bool:
        ra, rb = self.find(a), self.find(b)
        if ra == rb:
            return False
        if self._size[ra] < self._size[rb]:
            ra, rb = rb, ra
        self._parent[rb] = ra                      # smaller tree under larger
        self._size[ra] += self._size[rb]
        self.components -= 1
        return True

def kruskal[N: Hashable](edges: list[tuple[float, N, N]]) -> tuple[float, list[tuple[N, N]]]:
    ds: DisjointSet[N] = DisjointSet()
    total, chosen = 0.0, []
    for w, u, v in sorted(edges, key=lambda e: e[0]):
        if ds.union(u, v):                         # skip edges that would form a cycle
            total += w
            chosen.append((u, v))
    return total, chosen

links = [(4.0, "hq", "dc1"), (1.0, "hq", "dc2"), (2.0, "dc1", "dc2"), (7.0, "dc1", "edge")]
print(kruskal(links))                              # (10.0, [('hq', 'dc2'), ('dc1', 'dc2'), ('dc1', 'edge')])
```

## 11. Dynamic programming

Memoised recursion with `functools.cache` (top-down), then bottom-up when depth or memory matters.

```python
from functools import cache

@cache
def ways_to_climb(n: int) -> int:
    if n <= 1:
        return 1
    return ways_to_climb(n - 1) + ways_to_climb(n - 2)

print(ways_to_climb(80))                           # 37889062373143906
```

Pitfall: recursion depth equals the problem size, so `ways_to_climb(5000)` raises `RecursionError` (§17). Convert to a bottom-up loop that keeps only the live state (`a, b = b, a + b`).

Edit distance (Levenshtein) for fuzzy matching, O(m·n) time, O(n) space with two rows:

```python
def edit_distance(a: str, b: str) -> int:
    if len(a) < len(b):
        a, b = b, a                                # keep the row short
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1,            # delete
                           cur[j - 1] + 1,         # insert
                           prev[j - 1] + (ca != cb)))   # substitute
        prev = cur
    return prev[-1]

def fuzzy_lookup(query: str, vocab: list[str], max_dist: int = 2) -> list[str]:
    scored = ((edit_distance(query, w), w) for w in vocab)
    return [w for d, w in sorted(scored) if d <= max_dist]

print(edit_distance("kitten", "sitting"))          # 3
print(fuzzy_lookup("recieve", ["receive", "relieve", "deceive", "retrieve"]))
# ['relieve', 'receive', 'retrieve']  (a transposition costs 2 edits)
```

0/1 knapsack as budget allocation: maximise value under a cost cap, O(items × budget) time, O(budget) space.

```python
def best_value(items: list[tuple[str, int, int]], budget: int) -> int:
    best = [0] * (budget + 1)
    for _name, cost, value in items:
        for b in range(budget, cost - 1, -1):          # downwards: each item used once
            best[b] = max(best[b], best[b - cost] + value)
    return best[budget]

features = [("search", 4, 10), ("sso", 3, 7), ("export", 2, 4), ("dark", 1, 2)]
print(best_value(features, 6))                     # 14 (search + export)
```

Longest common subsequence length, the idea behind diff. For real diffs use `difflib` (§13): it finds longest contiguous matching blocks, which is a different heuristic, not a strict LCS.

```python
def lcs_len(a: list[str], b: list[str]) -> int:
    prev = [0] * (len(b) + 1)
    for x in a:
        cur = [0]
        for j, y in enumerate(b):
            cur.append(prev[j] + 1 if x == y else max(prev[j + 1], cur[j]))
        prev = cur
    return prev[-1]

old = ["import os", "import sys", "import re", "main()"]
new = ["import os", "import re", "import json", "main()"]
print(lcs_len(old, new))                           # 3 lines unchanged
```

Caching functions on instance methods leaks the instance; see the Python 3 Performance guide (caching). `@cache` is unbounded: use `@lru_cache(maxsize=...)` for long-lived services.

## 12. Greedy algorithms

Greedy works when a local optimum is provably global (interval scheduling, Huffman, Dijkstra). Always check with a counterexample or a brute-force oracle (§16).

```python
from dataclasses import dataclass

@dataclass(slots=True, frozen=True)
class Meeting:
    title: str
    start: int
    end: int

def max_meetings(ms: list[Meeting]) -> list[Meeting]:
    """Most non-overlapping meetings: always take the earliest finish."""
    chosen: list[Meeting] = []
    last_end = float("-inf")
    for m in sorted(ms, key=lambda m: m.end):
        if m.start >= last_end:
            chosen.append(m)
            last_end = m.end
    return chosen

cal = [Meeting("standup", 9, 10), Meeting("design", 9, 12), Meeting("1:1", 10, 11),
       Meeting("review", 11, 13), Meeting("retro", 12, 14)]
print([m.title for m in max_meetings(cal)])        # ['standup', '1:1', 'review']
```

Caveat: greedy coin change is optimal only for canonical coin systems.

```python
def greedy_coins(coins: list[int], amount: int) -> int:
    n = 0
    for c in sorted(coins, reverse=True):
        n, amount = n + amount // c, amount % c
    return n if amount == 0 else -1

def dp_coins(coins: list[int], amount: int) -> int:
    inf = amount + 1
    best = [0] + [inf] * amount
    for a in range(1, amount + 1):
        best[a] = min((best[a - c] + 1 for c in coins if c <= a), default=inf)
    return best[amount] if best[amount] < inf else -1

print(greedy_coins([1, 5, 10, 25], 63), dp_coins([1, 5, 10, 25], 63))   # 6 6
print(greedy_coins([1, 3, 4], 6), dp_coins([1, 3, 4], 6))               # 3 2  (greedy: 4+1+1)
```

## 13. Strings

CPython's `in`, `str.find` and `str.count` use a tuned C search (two-way algorithm): do not hand-write substring search in Python, it is orders of magnitude slower.

KMP (failure table, one forward pass, no backtracking in the text) matters only when you scan a stream that never fits in memory and need all overlapping matches with guaranteed O(n + m): feed chunks and carry the matcher state. For in-memory text, `find` in a loop (`start = text.find(p, start + 1)`) gives overlapping matches.

Rolling hash (Rabin-Karp) updates a window's hash in O(1) (`h = (h - out * base**(n-1)) * base + in`, modulo a large prime), which finds duplicate or multi-pattern substrings in one pass; always verify a hash match to rule out collisions. In Python, prefer a `set` of slices for small inputs.

Standard library for similarity: `difflib`.

```python
import difflib

cmds = ["install", "uninstall", "upgrade", "list", "search"]
print(difflib.get_close_matches("instal", cmds, n=2, cutoff=0.6))   # ['install', 'uninstall']

sm = difflib.SequenceMatcher(None, "release-1.2.0", "release-1.3.0")
print(round(sm.ratio(), 3))                        # 0.923 (also: unified_diff, ndiff)
```

`SequenceMatcher` is O(n²) worst case; for large vocabularies use an index (n-gram, BK-tree) or a library such as `rapidfuzz`.

String building: join once (`",".join(parts)`); `s += piece` in a loop is O(n²) wherever the CPython refcount-1 optimisation does not apply.

## 14. Randomized and streaming

Reservoir sampling picks k uniform items from a stream of unknown length in O(k) memory:

```python
import random
from collections.abc import Iterable

def reservoir_sample[T](stream: Iterable[T], k: int, rng: random.Random) -> list[T]:
    sample: list[T] = []
    for i, item in enumerate(stream):
        if i < k:
            sample.append(item)
        elif (j := rng.randrange(i + 1)) < k:      # item survives with probability k / (i + 1)
            sample[j] = item
    return sample

rng = random.Random(42)                            # seeded instance: reproducible, no global state
picked = reservoir_sample((f"req-{i}" for i in range(1_000_000)), 3, rng)
print(len(set(picked)))                            # 3 distinct
```

Use a local `random.Random(seed)` in tests and simulations; `random` is not cryptographic: use `secrets` for tokens (Python 3 Secure Coding guide).

Batching an iterator (bulk inserts, API pages): `itertools.batched` (3.12+, `strict=` option).

```python
from itertools import batched

print([list(b) for b in batched(range(7), 3)])     # [[0, 1, 2], [3, 4, 5], [6]]
```

Approximate counting (cardinality, frequency in sublinear memory) needs probabilistic sketches (HyperLogLog, Count-Min, Bloom filter). They are not in the stdlib; use a library or a database feature (Redis `PFADD`, Postgres extensions) instead of writing your own.

## 15. Bit tricks

```python
n = 0b1011_0110
print(n.bit_count())                               # 5 (population count, 3.10+)
print(n & -n)                                      # 2 (lowest set bit)
print((n & (n - 1)) == 0, (64 & 63) == 0)            # False True: power-of-two test is x & (x - 1) == 0
```

Bitmasks as compact sets: `enum.IntFlag` for permissions (`Perm.READ | Perm.WRITE`, `Perm.WRITE in user`, `user & ~Perm.WRITE`), XOR + `bit_count` for Hamming distance between fingerprints:

```python
print((0b1011 ^ 0b0110).bit_count())               # 3
```

Python ints are arbitrary precision, so `~x` is `-x - 1` (negative): mask with `& 0xFFFF_FFFF` when emulating fixed-width integers.

## 16. Testing algorithms

Compare the fast implementation against a trivially correct brute force on random inputs (property-based testing; see Python 3 Testing Guide §8). `hypothesis` is third-party, so this block needs it installed.

```python
from hypothesis import given, strategies as st

def max_subarray_fast(xs: list[int]) -> int:           # Kadane, O(n)
    best = cur = xs[0]
    for x in xs[1:]:
        cur = max(x, cur + x)
        best = max(best, cur)
    return best

def max_subarray_brute(xs: list[int]) -> int:          # O(n^2) oracle
    return max(sum(xs[i:j]) for i in range(len(xs)) for j in range(i + 1, len(xs) + 1))

@given(st.lists(st.integers(-100, 100), min_size=1, max_size=30))
def test_matches_oracle(xs: list[int]) -> None:
    assert max_subarray_fast(xs) == max_subarray_brute(xs)

test_matches_oracle()
print("ok")
```

Always test: empty, single, duplicates, sorted/reverse, negatives, disconnected graphs.

## 17. Performance notes

- Deep recursion (DFS on 10^5 nodes): use an explicit stack. The default limit is 1000 frames; raising it with `sys.setrecursionlimit` is a last resort (deep recursion through C code, e.g. `repr`/`json` of nested data, can still overflow the C stack) and never belongs in library code.
- `pop(0)` / `insert(0, x)` in loops: `deque`. `x in list` in loops: `set`, or sort + `bisect`.
- `s += t` in loops: `"".join`, or `io.StringIO`.
- `sorted(key=)` computes the key once per item; precompute outside if shared.
- Numeric arrays: `array.array`, NumPy, `memoryview`. Python-level loops dominating: vectorise (Python 3 Performance guide).
- `lru_cache` on large domains: bound `maxsize`.

```python
import sys

def depth(n: int) -> int:
    return 0 if n == 0 else 1 + depth(n - 1)

print(sys.getrecursionlimit())                     # 1000
try:
    depth(10_000)
except RecursionError as exc:
    print(type(exc).__name__)                      # RecursionError
```

Constant factors matter at small n: for under ~50 elements, a `list` scan often beats a `set` lookup plus build. Measure with `timeit` or a profiler before optimising; asymptotics decide only once n is large.

## 18. Pattern quick reference

| Pattern | When | Python idiom |
|---|---|---|
| Hash map / set | membership, counting, dedupe, complement lookup | `set`, `Counter`, `dict.get` |
| Two pointers | sorted input, pair sums, in-place compaction | `lo, hi = 0, len(a) - 1` |
| Sliding window | contiguous subarray with a constraint | running sum, `deque`, `last_seen` dict |
| Binary search | sorted data, or monotonic yes/no over a value range | `bisect_left(..., key=)`, hand-rolled `lo < hi` |
| Heap | top-k, merge k streams, scheduler, running median | `heapq.nlargest`, `heapq.merge`, `heappush_max` |
| Monotonic stack/deque | next greater, spans, window max | `list` stack, `deque` of indices |
| BFS | fewest hops, level order | `deque` + `prev` dict |
| DFS | components, paths, backtracking | explicit stack |
| Dijkstra | weighted shortest path, non-negative | `heapq` + lazy deletion |
| Topological sort | dependencies, build order | `graphlib.TopologicalSorter` |
| Union-find | dynamic connectivity, Kruskal | `DisjointSet` (§10) |
| DP | overlapping subproblems, optimal substructure | `@cache`, then bottom-up rows |
| Greedy | provable local optimum (intervals) | `sorted(key=...)` then one pass |
| Trie | prefix search | nested `dict` nodes |
| Bitmask | subsets, flags, tiny sets | `int`, `IntFlag`, `bit_count` |
| Reservoir sampling | uniform sample of a stream | `rng.randrange(i + 1)` |

## 19. Cheat sheet

```text
x in set(items)                                   # never `in list` inside loops
Counter(xs).most_common(k); defaultdict(list)     # count / group
sorted(rows, key=attrgetter("a", "b"))            # stable, multi-key
bisect_left(a, x); bisect_right(a, x, key=f)      # key= since 3.10
heapq.nlargest(k, it, key=f); heapq.merge(*its)   # top-k, k-way merge
heappush(h, (prio, next(counter), task))          # tie-breaker
deque(maxlen=n); q.popleft()                      # window / FIFO
TopologicalSorter(deps).static_order()            # CycleError on cycles
@cache                                            # depth = problem size
text.find(p); ",".join(parts)                     # C search; join, not +=
batched(it, n); random.Random(seed); frozendict(cfg)
```

Checklist:
- [ ] No `x in list` or `pop(0)` inside a loop
- [ ] Heap entries have a tie-breaker; stale entries skipped on pop
- [ ] Recursion depth bounded, or an explicit stack
- [ ] Greedy choice proved or checked against a brute-force oracle
- [ ] Edge cases tested: empty, single, duplicates, cycles, disconnected
- [ ] Seeded `random.Random` and injected clocks in tests

See also: Python 3 Performance (§8 measured costs, caching), Python 3 Testing Guide (§8 hypothesis), Python 3 Type Hints Guide (PEP 695, Protocols), Python 3 Toolbox (§3 itertools, functools).
