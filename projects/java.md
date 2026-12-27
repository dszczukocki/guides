# Java 25

You know Java at work. Java 25 (LTS, September 2025) and the LTS and feature releases before it added features that change how you write servers: virtual threads (final since Java 21), scoped values, the Class-File API and compact object headers. The five projects below use these features in real tools. Each project also shows you the JDK internals that frameworks hide from you. Use Java 25 for all projects.

## Projects at a glance

| # | Project | Size | Difficulty | Main skills |
|---|---------|------|------------|-------------|
| 1 | [HTTP/1.1 server on virtual threads](#1-http11-server-on-virtual-threads) | M | ★★☆ | sockets, HTTP parsing, keep-alive, virtual threads, load testing, pinning |
| 2 | [Fan-out BFF aggregator](#2-fan-out-bff-aggregator-with-structured-concurrency-and-scoped-values) | M | ★★☆ | structured concurrency (preview), `ScopedValue`, deadlines, cancellation |
| 3 | [Compile-time DI container](#3-compile-time-di-container-with-an-annotation-processor) | M | ★★☆ | annotation processing, code generation, graph algorithms, compiler errors |
| 4 | [Bytecode toolkit and timing agent](#4-bytecode-toolkit-and-timing-agent-with-the-class-file-api) | M | ★★☆ | `java.lang.classfile`, `java.lang.instrument`, JVM class loading |
| 5 | [JFR and GC tuning clinic](#5-jfr-and-gc-tuning-clinic) | M | ★★☆ | JFR, JMC, async-profiler, GC logs, ZGC, compact object headers |

Recommended order: 1, then 2. Projects 3, 4 and 5 are independent. Project 2 reuses ideas from project 1.

---

## 1. HTTP/1.1 server on virtual threads

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java at work level. Basic TCP knowledge. No framework knowledge needed.

### Description
Build an HTTP/1.1 server with only `java.net.ServerSocket` and `Socket`. The server parses requests, routes them to handlers, serves static files and supports keep-alive connections. Each connection runs on its own virtual thread. Then you load test the server and compare it with `com.sun.net.httpserver.HttpServer` from the JDK.

Servers such as Tomcat, Jetty and Netty do this work for you. Spring Boot and Helidon now offer virtual-thread modes. You build the small core that they contain.

### Why this project is worth it
- You learn how HTTP/1.1 looks on the wire: request line, headers, `Content-Length`, chunked bodies, `Connection: keep-alive`.
- You learn the thread-per-request model with cheap threads. This is the main reason for virtual threads, and you can measure it.
- You learn to find problems that block a carrier thread (pinning) and to read the evidence.
- You get numbers. You can explain to a colleague why a virtual-thread server needs no reactive code.

### Suggested tech stack
- Java 25 standard library: `ServerSocket`, `Executors.newVirtualThreadPerTaskExecutor()`, `java.nio.file`.
- JUnit 5 — tests for the parser.
- `wrk`, `hey` or `oha` — load generators. Install one with Homebrew.
- `jcmd Thread.dump_to_file -format=json` — thread dumps that include virtual threads.
- JFR event `jdk.VirtualThreadPinned` — shows pinning.

### Expected outcomes
- A server that passes `curl` checks for GET, HEAD and POST, keep-alive and static files.
- A benchmark table: your server and `HttpServer`, with 100, 1,000 and 10,000 concurrent connections.
- A short note that shows what happens to throughput when a handler blocks for 200 ms.
- At the end you can explain: how a virtual thread mounts on a carrier thread, why blocking I/O is cheap on it, what pinning is, and why JDK 24 and later removed most pinning for `synchronized` (JEP 491).

### Plan of actions
1. **[Mandatory]** Write a request parser. It reads the request line, headers and a body with `Content-Length`. Done when unit tests pass for valid and broken requests.
2. **[Mandatory]** Write a response writer with status line, headers and body. Done when `curl -v` shows a correct response.
3. **[Mandatory]** Accept connections in a loop. Start one virtual thread per connection with `newVirtualThreadPerTaskExecutor()`. Done when 100 parallel `curl` calls succeed.
4. **[Mandatory]** Add keep-alive. Read many requests from one socket. Close the socket on `Connection: close`, on error and after an idle timeout. Done when `wrk` reports 0 socket errors and the server log shows many requests for each accepted connection.
5. **[Mandatory]** Add a router for method and path, with a path parameter such as `/users/{id}`. Done when unknown paths return 404 and wrong methods return 405.
6. **[Mandatory]** Serve static files. Reject paths that leave the root directory (`../`). Done when a test with `GET /../secret` returns 403 or 404.
7. **[Mandatory]** Load test your server and `HttpServer` with the same handler and the same machine. Record requests per second and p99 latency. Done when you have a table. `HttpServer` uses one dispatcher thread when no executor is set. For a fair comparison, call `setExecutor(Executors.newVirtualThreadPerTaskExecutor())` and record which executor you used.
8. **[Mandatory]** Add a handler that sleeps 200 ms. Run the load test again with 10,000 connections. Compare with a fixed pool of 200 platform threads. Done when the table shows the difference.
9. **[Optional]** Call a handler that holds a native frame or a `synchronized` block around blocking I/O. Check pinning with the JFR event `jdk.VirtualThreadPinned`. Since JEP 491 (JDK 24), a `synchronized` block around blocking I/O does not pin on Java 25. You will see no `jdk.VirtualThreadPinned` event for it. This is the expected result. Native frames (JNI, or an FFM upcall that blocks) still pin.
10. **[Optional]** Add chunked transfer encoding for responses.

### Pitfalls and tips
- The HTTP parser is the main source of bugs. Limit the size of the request line, the headers and the body. Without limits, one client can exhaust memory.
- Read from the socket with a buffered stream. A read of one byte per call is slow even on virtual threads.
- Wrap the socket read with a timeout (`setSoTimeout`). A client that never sends data holds a virtual thread forever.
- A load test on the same laptop as the server shows laptop limits, not server limits. Limit the file descriptors (`ulimit -n`) and record the value. Use a Linux VM if possible.
- Virtual threads help with blocking I/O. They do not help with CPU-bound work. Do not claim they make code faster.
- Path traversal in static files is a real security bug. Test it before you publish the code.

### Stretch goals
- Add HTTP/1.1 pipelining tests and a simple TLS listener with `SSLServerSocket`.

---

## 2. Fan-out BFF aggregator with structured concurrency and scoped values

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java at work level. Project 1 is helpful, but not required.

### Description
Build a "backend for frontend" service. One request to `/dashboard` calls five slow backend services in parallel. The service merges the answers into one JSON response. Each request has a deadline. If one mandatory backend fails, the service cancels the other calls. Optional backends can fail, and the service returns partial data. Request data (a trace ID and the user) travels in a `ScopedValue`.

This pattern exists in every API gateway and mobile backend. You build five fake backends in the same project, so you can set their latency and failure rate.

### Why this project is worth it
- You learn structured concurrency: the lifetime of a child task is inside the scope of the parent task. A leaked task is not possible by design.
- You learn `ScopedValue` as the replacement for `ThreadLocal` in virtual-thread code. `ScopedValue` is final in Java 25.
- You learn deadlines and cancellation, which many services do wrong.
- You compare the result with `CompletableFuture`. You see which one is easier to read and to debug.

### Suggested tech stack
- Java 25 with `--enable-preview` — `StructuredTaskScope` is a **preview** API in Java 25.
- `ScopedValue` — final in Java 25. It needs no preview flag.
- `java.net.http.HttpClient` — calls to the backends.
- `com.sun.net.httpserver.HttpServer` or your server from project 1 — the front endpoint and the fake backends.
- Jackson or another JSON library — merges answers.
- `hey` or `oha` — load generator.

### Expected outcomes
- A service that returns the merged answer in about the time of the slowest mandatory backend, not the sum of all backends.
- Tests that show: cancellation on first failure, partial answers for optional backends, and a deadline that stops all calls.
- A comparison note: the same service with `CompletableFuture`, with the number of lines and the failure behavior.
- At the end you can explain: what structured concurrency guarantees, why `ScopedValue` is immutable and bound to a scope, and why preview APIs can change.

### Plan of actions
1. **[Mandatory]** Write five fake backends with configurable delay and failure rate. Done when you can change them with query parameters.
2. **[Mandatory]** Write a sequential version of `/dashboard`. Measure the latency. Done when the latency is about the sum of the delays.
3. **[Mandatory]** Bind a trace ID and a user in a `ScopedValue` for each request. Read them in the client code that calls the backends. Done when each backend call sends the trace ID as a header.
4. **[Mandatory]** Write the parallel version with `StructuredTaskScope`. Fork one subtask for each backend and join them. Done when the latency is about the slowest backend.
5. **[Mandatory]** Fail fast. If a mandatory backend fails, cancel the other subtasks. Done when a test shows that slow siblings stop early.
6. **[Mandatory]** Add a deadline for the whole request. Done when a request with a slow backend returns an error after the deadline and no subtask runs afterward.
7. **[Mandatory]** Make two backends optional. Return partial data and a list of missing parts. Done when a test with a failing optional backend returns 200. Tip: with the default joiner in Java 25, any failed subtask fails the whole scope. Catch failures inside the optional subtasks, or use a custom `Joiner`.
8. **[Mandatory]** Write the `CompletableFuture` version. Compare the code, the cancellation behavior and the stack traces. Done when the comparison note exists.
9. **[Optional]** Check that forked subtasks inherit the `ScopedValue` bindings automatically. Show that a thread from a plain executor or a `CompletableFuture` does not see them.
10. **[Optional]** Run a load test and look at thread dumps (`jcmd <pid> Thread.dump_to_file -format=json`).

### Pitfalls and tips
- `StructuredTaskScope` is a preview API in Java 25. The API changed between preview releases of Java 21 to 25. Read the Javadoc of your exact JDK. Do not copy code from older blog posts.
- You must compile and run with `--enable-preview`. Class files that use preview features run only on the same Java version.
- A `ScopedValue` has no setter. You bind a value for the run of one operation. This is the reason it is safe and cheap.
- Cancellation in Java uses interruption. A task that ignores interrupts does not stop. Test that your `HttpClient` calls stop on cancel.
- A deadline must cover the whole request. A timeout for each call is not the same thing.

### Stretch goals
- Add a bulkhead (a limit of parallel calls for each backend) with a `Semaphore`.

---

## 3. Compile-time DI container with an annotation processor

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java at work level. You used Spring or Guice as a user.

### Description
Build a small dependency injection library in the style of Dagger and Micronaut. You mark classes with `@Component` and constructors with `@Inject`. An annotation processor reads these marks during compilation. It builds the dependency graph and generates Java source code for factories. At run time, no reflection scans the classpath.

The processor must report clear compile errors: a missing dependency, a dependency cycle, and an ambiguous binding. Dagger, Micronaut, Quarkus and MapStruct use this technique to reduce start-up time and to find errors early.

### Why this project is worth it
- You learn how Spring-like containers work: scopes, constructor injection, the dependency graph.
- You learn `javax.annotation.processing`, the compiler model (`Element`, `TypeMirror`) and source generation. You can then read the code of Dagger and Lombok-like tools.
- You practice a graph algorithm (topological sort, cycle detection) in a real tool.
- You learn why compile-time DI is common in native-image and fast-start-up setups.

### Suggested tech stack
- Java 25 — `javax.annotation.processing.AbstractProcessor`, `javax.lang.model`.
- Plain `Filer` with text templates — generates source. This is the default. JavaPoet is optional. `square/javapoet` is no longer actively maintained, so use the `palantir/javapoet` fork if you want it.
- `google/compile-testing` or `javax.tools.JavaCompiler` — tests that compile code and check errors.
- Maven or Gradle with a multi-module build — one module for the processor, one for the demo app.

### Expected outcomes
- A library with the annotations `@Component`, `@Inject`, `@Singleton` and optionally `@Named`.
- A demo app with at least eight classes that starts with generated code and no reflection.
- Compile errors that show the class name, the missing type and the full cycle path.
- At the end you can explain: how the compiler calls processors in rounds, what an `Element` is, and why generated code is faster at start-up than reflection.

### Plan of actions
1. **[Mandatory]** Create the multi-module build: `annotations`, `processor`, `demo`. Register the processor with `META-INF/services/javax.annotation.processing.Processor`. On Java 23 and later, `javac` does not run processors from the plain classpath. In Maven, put the processor in `maven-compiler-plugin` `<annotationProcessorPaths>`. In Gradle, use the `annotationProcessor` configuration. As an alternative, pass `-proc:full`. Done when the processor prints a note during the build of `demo`.
2. **[Mandatory]** Define the annotations. Done when the demo code compiles with them.
3. **[Mandatory]** Read all `@Inject` constructors. Build a model: for each class, the list of required types. Done when the processor prints the model.
4. **[Mandatory]** Resolve bindings. Report a compile error for a missing type with `Messager.printMessage(ERROR, ..., element)`. Done when the error points to the right line in the IDE.
5. **[Mandatory]** Detect cycles with depth-first search. Print the full path `A -> B -> C -> A`. Done when a test shows the message.
6. **[Mandatory]** Generate one factory class for each component and a `Container` class that builds objects in dependency order. Done when the demo app runs with no reflection.
7. **[Mandatory]** Add singleton scope. Done when two requests for the same type return the same object.
8. **[Mandatory]** Write compile tests for the good case and for three error cases. Done when the tests run in the build.
9. **[Optional]** Add qualifiers with `@Named` and an interface binding with `@Provides` methods.
10. **[Optional]** Measure start-up time against Spring or Guice for the same graph.

### Pitfalls and tips
- Processors run in rounds. Generated files can contain annotations that the next round processes. Check `roundEnv.processingOver()` before the final output.
- Do not write the same file twice. The `Filer` throws an error for the second write.
- Pass the originating `Element` to `Filer.createSourceFile`. For Gradle incremental processing this is not enough. The processor must also declare itself isolating or aggregating in `META-INF/gradle/incremental.annotation.processors`.
- If the processor does nothing and prints no error, check first how `javac` finds it. Since JDK 23 the default is not to run processors from the classpath. The JDK changed this for security and build reproducibility. Use `annotationProcessorPaths`, the `annotationProcessor` configuration or `-proc:full`.
- Use `Types` and `Elements` utilities to compare types. Do not compare type names as text. Generics break text comparison.
- Test the error messages as carefully as the generated code. A good message is the main value of a compile-time tool.

### Stretch goals
- Add a `@Module` concept that groups bindings, and a graph report as a Graphviz file.

---

## 4. Bytecode toolkit and timing agent with the Class-File API

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java at work level. Basic knowledge of the JVM stack model helps.

### Description
Build two tools with the Class-File API (`java.lang.classfile`, final since Java 24, JEP 484). The first tool reads `.class` files or JARs and prints the classes, the methods and a call graph. The second tool is a Java agent (`java.lang.instrument`). It transforms classes when they load and adds timing code to chosen methods. The agent prints a table of call counts and total time at JVM exit.

Profilers, APM agents (OpenTelemetry Java agent, Datadog), Mockito and Hibernate use bytecode transformation. They use ASM or ByteBuddy. The JDK itself now uses the Class-File API instead of its internal ASM copy.

### Why this project is worth it
- You learn what a `.class` file contains: constant pool, methods, `Code` attribute, stack-map frames.
- You learn how a Java agent works: `premain`, `Instrumentation`, `ClassFileTransformer`, class loading.
- You use the new standard API. This knowledge replaces ASM for new code.
- You see what an APM agent does to your application.

### Suggested tech stack
- Java 25 — `java.lang.classfile`, `java.lang.instrument`.
- `javap -c -v` — a reference to check your output.
- `jar` tool and a `MANIFEST.MF` with `Premain-Class` — packages the agent.
- A demo app with a few classes — the agent target.
- JUnit 5 — tests that load transformed classes.

### Expected outcomes
- A command `bytecode-tool callgraph app.jar` that prints method calls as text and as a Graphviz file.
- An agent JAR. The command `java '-javaagent:timing.jar=com.example.*' -jar app.jar` prints a timing table.
- A test that checks that transformed classes pass verification.
- At the end you can explain: the structure of a class file, why stack-map frames exist, and when an agent transformer runs.

### Plan of actions
1. **[Mandatory]** Read a class with `ClassFile.of().parse(bytes)`. Print the class name, the super class and the method names. Done when the output matches `javap`.
2. **[Mandatory]** Walk the code elements of each method. Collect `invoke*` instructions. Done when you list all callees of one method correctly.
3. **[Mandatory]** Build the call graph for a JAR. Write it as text and as Graphviz. Done when the graph of a small app is correct.
4. **[Mandatory]** Write a class transformer with the Class-File API that wraps a method. It records `System.nanoTime()` at entry and in a `finally` handler. Done when a transformed demo class runs and prints a time.
5. **[Mandatory]** Move the transformer into a Java agent with `premain`. Package it with the manifest. Done when `-javaagent` changes a demo app with no source change.
6. **[Mandatory]** Add a filter by class name pattern from the agent argument. Skip JDK classes and the agent itself. Done when only chosen methods show in the table.
7. **[Mandatory]** Store counts and times in a thread-safe collector. Print a table with a shutdown hook. Done when a multi-threaded demo shows correct counts.
8. **[Mandatory]** Write a test that transforms a class, loads it and calls it. Done when the test passes with the JVM verifier on.
9. **[Optional]** Handle methods with exceptions, `static` methods and constructors.
10. **[Optional]** Compare the same agent with ByteBuddy. Compare the code size.

### Pitfalls and tips
- Return `null` from `ClassFileTransformer.transform` when you do not change a class. A wrong transform breaks the whole JVM start.
- Do not instrument the code that your agent calls. This causes endless recursion. Use a guard.
- Exceptions in a transformer are swallowed by the JVM in many cases. Catch them yourself and log them.
- Exit paths matter. A timing wrapper must record the time for normal returns and for exceptions.
- Java versions: the Class-File API is final in Java 24 and later. Do not use it on older JDKs.
- Use this only on your own applications. Changing code in third-party production systems can break licenses and support contracts.

### Stretch goals
- Add a method-level sampling mode, and export the table as JSON.

---

## 5. JFR and GC tuning clinic

**Size:** M · **Difficulty:** ★★☆ · **Prerequisites:** Java at work level. Basic Linux commands.

### Description
Write a service with planted problems: a memory leak, a lock contention point, an allocation-heavy hot loop and a slow database-like call. Then act as a doctor. Use JDK Flight Recorder (JFR) and JDK Mission Control (JMC), async-profiler and GC logs to find each problem. Compare G1 and ZGC under load. Try compact object headers. Write a diagnosis report with evidence.

Production performance work follows this loop: measure, find the cause, change one thing, measure again. This project trains the loop on a safe target.

### Why this project is worth it
- You learn the standard JDK tools that work on production systems with low overhead.
- You learn to read GC logs and flame graphs, and to say what they prove.
- You learn the trade-off of collectors: throughput, pause time and memory.
- You write a diagnosis report. This is the document that senior engineers write.

### Suggested tech stack
- Java 25 — `jcmd`, `jfr`, `-XX:StartFlightRecording`, `-Xlog:gc*`.
- JDK Mission Control — GUI for JFR files. Install it separately.
- async-profiler — CPU and allocation flame graphs. On macOS some modes are limited. Use a Linux VM for full features.
- `wrk` or `oha` — load generator.
- A small HTTP service (use project 1 or `HttpServer`) — the target.

### Expected outcomes
- A target service with four planted problems and a README that hides the answers (in a separate file). You plant the bugs, so you know the answers. Ask a colleague or an LLM to plant them, or wait a week before you diagnose.
- A JFR file and a flame graph for each problem, with the finding in one sentence.
- A comparison table: G1 against ZGC (generational in Java 25) for throughput, p99 latency and memory use.
- A measurement of `-XX:+UseCompactObjectHeaders` (product feature in Java 25) for heap size and throughput.
- At the end you can explain: how generational GC works, what a safepoint is, what JFR samples, and why a flame graph can mislead.

### Plan of actions
1. **[Mandatory]** Write the target service with four endpoints. Each endpoint has one planted problem. Done when a load test makes each problem visible.
2. **[Mandatory]** Start with `-XX:StartFlightRecording` and record 2 minutes under load. Open the file in JMC. Done when you see the hot methods and the GC events.
3. **[Mandatory]** Find the memory leak. Use the old-object sample event (`jdk.OldObjectSample`) or a heap dump. Done when you name the leaking collection and fix it.
4. **[Mandatory]** Find the lock contention with JFR. For `synchronized`, look at `jdk.JavaMonitorEnter`. For `ReentrantLock`, look at `jdk.ThreadPark`. Fix it. Done when the throughput rises and the evidence shows it.
5. **[Mandatory]** Find the allocation hot spot with an allocation profile. Reduce allocations. Done when the GC rate falls in the logs.
6. **[Mandatory]** Run the same load with G1 and with ZGC. Record `-Xlog:gc*` output. Done when the comparison table is complete.
7. **[Mandatory]** Run with and without `-XX:+UseCompactObjectHeaders`. Record the heap use after GC. Done when the table shows the difference.
8. **[Mandatory]** Write the diagnosis report. For each problem write: symptom, evidence, cause, fix and result. Done when each claim has a number or a screenshot.
9. **[Optional]** Create a CPU flame graph with async-profiler. Compare it with the JFR result.
10. **[Optional]** Write a custom JFR event for one business operation.

### Pitfalls and tips
- Change one thing for each run. If you change two settings, you cannot say which one helped.
- Warm up the JIT before you measure. Discard the first minute.
- Fix the heap size (`-Xms` equal to `-Xmx`) for GC comparisons. Otherwise heap resizing hides the result.
- Since Java 24 only generational ZGC exists. Old guides that show `-XX:+ZGenerational` are outdated.
- JFR samples at intervals. It can miss short events. A sampling profiler shows probability, not a full trace.
- Run the load generator on a different machine or VM if you can. Both programs compete for the same CPU on a laptop.

### Stretch goals
- Add a Shenandoah run if your JDK build has it. Add a regression test that checks p99 latency in CI.