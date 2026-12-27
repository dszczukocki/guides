# Python 3 Most Useful Libraries

Dec 24, 2026

This guide lists third-party libraries and tools. It groups them by purpose and ranks them in each group.

## How to read the ranks

- The rank compares a library with the other libraries in the same table. Rank 1 is the highest.
- The rank combines usability (API quality, documentation, maintenance) and popularity (PyPI downloads, GitHub activity, use in other projects).
- The rank is not a recommendation for your project. To select a library, read the "Use it when" column.
- "(select by X)" after a table name means: the rows do different jobs or serve different targets. They do not compete. Select the row for your X. Some rows can overlap. The "Use it when" column shows the difference.
- "Legacy" means: keep it in existing code, but do not use it for new code.
- The "Stdlib first" line shows the standard-library modules to try before you add a dependency.
- Download counts change every month. The ranks show the relative order, not exact numbers. For current numbers, use pypistats.org or the "top-pypi-packages" list.

## Contents

- Project tooling
  - [1. Packaging and environments](#1-packaging-and-environments)
  - [2. Code quality](#2-code-quality)
  - [3. Testing](#3-testing)
  - [24. Performance and profiling](#24-performance-and-profiling)
  - [25. Documentation](#25-documentation)
- Web and network
  - [4. HTTP, networking and messaging](#4-http-networking-and-messaging)
  - [5. Web frameworks and servers](#5-web-frameworks-and-servers)
  - [21. Web scraping and browser automation](#21-web-scraping-and-browser-automation)
- Data
  - [6. Data validation and serialization](#6-data-validation-and-serialization)
  - [7. Databases](#7-databases)
  - [8. Dataframes and arrays](#8-dataframes-and-arrays)
  - [9. Scientific computing](#9-scientific-computing)
  - [10. Visualization](#10-visualization)
  - [11. Notebooks and REPL](#11-notebooks-and-repl)
  - [20. File formats and documents](#20-file-formats-and-documents)
- AI
  - [12. Machine learning](#12-machine-learning)
  - [13. Natural language processing](#13-natural-language-processing)
  - [14. LLM and AI applications](#14-llm-and-ai-applications)
- Application building
  - [15. CLI and TUI](#15-cli-and-tui)
  - [28. GUI](#28-gui)
  - [17. Configuration](#17-configuration)
  - [18. Logging and observability](#18-logging-and-observability)
- Runtime and operations
  - [16. Async, concurrency and distributed computing](#16-async-concurrency-and-distributed-computing)
  - [22. Task queues, scheduling and workflows](#22-task-queues-scheduling-and-workflows)
  - [27. Cloud and infrastructure](#27-cloud-and-infrastructure)
  - [23. Security and cryptography](#23-security-and-cryptography)
- Other
  - [19. Date, time, text and templates](#19-date-time-text-and-templates)
  - [26. General utilities](#26-general-utilities)
  - [29. Images, media and games](#29-images-media-and-games)

## 1. Packaging and environments

Stdlib first: `venv`, `ensurepip`.

Project managers:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | uv | Manages venvs, lock files, Python versions and CLI tools | You start a new project. It replaces pip, pip-tools, pipx, pyenv and virtualenv. |
| 2 | Poetry | Manages projects with a lock file | The project already uses it. Version 2 supports the standard `[project]` table. |
| 3 | Hatch | Manages projects and test matrices | You want environments, test matrices and a build backend from one tool. |
| 4 | PDM | Manages projects with standard metadata | The project already uses it. |

Non-PyPI environment managers:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | conda / pixi | Manages environments with conda-forge packages, including non-Python binaries | You need native libraries (CUDA, GDAL) that PyPI wheels do not supply. pixi is the faster, project-based tool. |

Installers (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pip | Installs packages | You cannot install uv, or you need the installer that comes with Python. |
| 2 | pipx | Installs CLI apps into isolated venvs | You do not use uv. `uv tool install` does the same. |

Build backends (select by target):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | setuptools | Build backend | The project already uses it, or you build C extensions with no other build tool. |
| 2 | hatchling | Build backend | You start a new pure-Python package and do not use uv. |
| 3 | uv_build | Build backend | You use uv and have a pure-Python package. `uv init --package` selects it. |
| 4 | scikit-build-core | Build backend for CMake projects | You build C or C++ extensions with CMake. |
| 5 | meson-python | Build backend for Meson projects | You build compiled extensions with Meson. NumPy and SciPy use it. |

Build and upload tools:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | build / twine | Build packages / upload them to PyPI | You do not use `uv build` and `uv publish`. |

Standalone executables:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | PyInstaller | Bundles an app and Python into one folder, or into one executable with `--onefile` | You give an app to users who do not have Python. |
| 2 | Nuitka | Compiles Python to a C-based executable | You need a compiled executable. Build time is longer than with PyInstaller. |

## 2. Code quality

Linters and formatters:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Ruff | Lints and formats code | You start any project. It replaces Flake8, isort, pyupgrade and Black (`ruff format`). |
| 2 | Black | Formats code | The project already uses it. For new code, `ruff format` gives almost the same output. |
| 3 | Pylint | Lints code with deep checks | You need checks that Ruff does not have, for example cross-module checks. |

Git hook runner:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pre-commit | Runs checks before each git commit | You share a repository with other people. |

Type checkers:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | mypy | Checks types | You need the largest plugin support (Django, pydantic). |
| 2 | Pyright | Checks types | You use VS Code (Pylance), or you need faster checks than mypy. |
| 3 | ty / Pyrefly | Check types, faster than mypy and Pyright (Astral / Meta) | You evaluate new tools. Examine the current status before you use one in production. |

## 3. Testing

Stdlib first: `unittest`, `unittest.mock`, `doctest`.

Runner and plugins (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pytest | Runs tests, gives fixtures | You write tests in any project. |
| 2 | coverage.py / pytest-cov | Measures line and branch coverage | You run tests in CI. |
| 3 | pytest-mock | Gives the `mocker` fixture for `unittest.mock` | You use many mocks in pytest. |
| 4 | pytest-xdist | Runs tests in parallel | The test suite is slow. |
| 5 | pytest-asyncio / AnyIO plugin | Runs async tests | You test async code. |
| 6 | tox / nox | Runs tests on many Python versions | You publish a library. nox uses Python config. tox uses INI or TOML. |

Test data and test doubles (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Faker | Makes fake names, addresses, dates | You need test data that looks real. |
| 2 | Hypothesis | Makes test inputs from rules (property-based testing) | You test parsers, serializers or pure logic with many input cases. |
| 3 | factory_boy | Makes model objects for tests | You need many Django or SQLAlchemy objects in tests. |
| 4 | responses / respx | Mock HTTP calls (Requests / HTTPX) | You test HTTP clients without a network. |
| 5 | time-machine / freezegun | Freeze the clock | You test time-dependent code. time-machine is faster. |
| 6 | Testcontainers | Starts real services (Postgres, Kafka) in Docker | You need integration tests against real dependencies. |

## 4. HTTP, networking and messaging

Stdlib first: `urllib.request` (simple requests), `socket`, `ssl`.

HTTP clients:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Requests | Sends HTTP requests (sync) | You write scripts and sync code. |
| 2 | HTTPX | Sends HTTP requests (sync and async, HTTP/2) | You need async, HTTP/2, or one API for sync and async code. It is still at version 0.x. |
| 3 | aiohttp | Sends and serves HTTP (async) | You need high concurrency in asyncio code. |
| 4 | urllib3 | Sends HTTP with connection pools (low level) | You need full control. Requests uses it. |

Other protocols (select by protocol):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | websockets | WebSocket client and server (asyncio and threads) | You need WebSocket connections. |
| 2 | Paramiko | SSH and SFTP client | You run commands or copy files over SSH. |
| 3 | Fabric | Runs commands on remote hosts over SSH | You automate many servers. It uses Paramiko. |
| 4 | dnspython | DNS queries and records | You need DNS data that `socket` does not give. |

Messaging and RPC (select by system):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | grpcio + protobuf | gRPC and Protocol Buffers | You build or call gRPC services. |
| 2 | confluent-kafka | Kafka client (librdkafka) | You produce or consume Kafka messages. |
| 3 | pika / aio-pika | RabbitMQ (AMQP) client, sync / async | You use RabbitMQ. |
| 4 | paho-mqtt | MQTT client | You connect to IoT devices or MQTT brokers. |

## 5. Web frameworks and servers

Frameworks:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | FastAPI | Async API framework with type hints and OpenAPI | You build a new JSON API. |
| 2 | Django | Full-stack framework: ORM, admin, auth, migrations | You build a database web app with HTML pages and an admin UI. |
| 3 | Flask | Small WSGI framework | You build small apps, internal tools or simple APIs. |
| 4 | Starlette | Small ASGI toolkit | You need ASGI without FastAPI features. FastAPI uses it. |
| 5 | Litestar | Async API framework | You want an alternative to FastAPI with more built-in features. |

Add-ons:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Django REST framework | Builds REST APIs on Django | You already use Django. |
| 2 | Django Ninja | Builds typed APIs on Django (FastAPI style) | You use Django and want type hints and OpenAPI. |

Servers (select by interface):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Uvicorn | ASGI server | You run FastAPI, Starlette or Litestar. Use `--workers` for many processes. |
| 2 | Gunicorn | WSGI HTTP server with pre-fork workers | You run Django or Flask in production. For Uvicorn workers, install `uvicorn-worker`. |
| 3 | Granian | ASGI and WSGI server (Rust) | You need high throughput. It has a smaller community. |

## 6. Data validation and serialization

Stdlib first: `dataclasses`, `json`.

Validation and models (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Pydantic | Validates and parses data from type hints | You get untrusted input, or you write API models and settings. |
| 2 | attrs | Makes classes without repeated code, with validators | You need more than `dataclasses` and you do not need parsing. |
| 3 | jsonschema | Validates data against JSON Schema | You must check data against a JSON Schema document. |
| 4 | marshmallow | Serializes and deserializes with schemas | You need schema-based serialization without type hints, or the project already uses it. |
| 5 | cattrs | Converts attrs and dataclass objects to and from dicts | You use attrs and need conversion. |

Fast serializers:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | orjson | Encodes and decodes JSON fast | JSON speed is a problem. It encodes datetime and dataclass types. For numpy arrays, set `OPT_SERIALIZE_NUMPY`. |
| 2 | msgspec | Encodes, decodes and validates JSON and MessagePack fast | You need the highest speed with validation. It has one main maintainer. |

## 7. Databases

Stdlib first: `sqlite3`.

Toolkits, ORMs and migrations (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | SQLAlchemy | SQL toolkit and ORM | You use a relational database. Use the 2.0-style API (`select()`, `Session.execute`). |
| 2 | Alembic | Migrates schemas for SQLAlchemy | You use SQLAlchemy. |
| 3 | SQLModel | Combines SQLAlchemy and Pydantic models | You build a small FastAPI project. |

Drivers (select by database):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | redis-py | Redis client, sync and async | You use Redis or Valkey. |
| 2 | psycopg (version 3) | PostgreSQL driver, sync and async | You use PostgreSQL. Install `psycopg[binary]` for prebuilt wheels. |
| 3 | PyMySQL / mysqlclient | MySQL and MariaDB drivers | You use MySQL. mysqlclient is faster (C). PyMySQL is pure Python. |
| 4 | PyMongo | MongoDB driver, sync and async | You use MongoDB. |
| 5 | pyodbc | ODBC driver interface | You use SQL Server or another ODBC database. |
| 6 | asyncpg | Async PostgreSQL driver, faster than psycopg in benchmarks | You have an async app with a high query volume. |
| 7 | oracledb | Oracle Database driver | You use Oracle. It replaces cx_Oracle. |

Legacy: psycopg2 (and psycopg2-binary). It still has more downloads than psycopg 3. Use psycopg 3 for new code.

## 8. Dataframes and arrays

Arrays:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | NumPy | N-dimensional arrays, vector math | You do numeric work. Almost every data library uses it. |

Dataframes:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pandas | Dataframes | You need the widest support in plotting and ML tools. |
| 2 | Polars | Dataframes, multi-threaded, with a lazy engine | You build new data pipelines or process large files. |

Columnar data and SQL engines (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | PyArrow | Columnar memory format, Parquet I/O | You move data between pandas, Polars, DuckDB and Parquet. |
| 2 | DuckDB | In-process SQL engine for Parquet, CSV and dataframes | You want to use SQL, or the data is larger than memory. |

## 9. Scientific computing

Stdlib first: `math`, `statistics`, `decimal`, `fractions`.

Libraries (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | SciPy | Optimization, statistics, signal processing, sparse matrices | You need numeric algorithms that NumPy does not have. |
| 2 | statsmodels | Statistical models, regression, time series | You need p-values and model summaries. |
| 3 | SymPy | Symbolic math | You do algebra, calculus or equation solving. |
| 4 | NetworkX | Graph algorithms | You analyze small and medium graphs. |

## 10. Visualization

Plotting:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Matplotlib | Static plots with full control | You need print-quality figures. seaborn and pandas plotting use it. |
| 2 | seaborn | Statistical plots on Matplotlib | You need quick statistical charts from dataframes. |
| 3 | Plotly | Interactive charts | You need interactive charts in notebooks and web pages. |
| 4 | Altair | Declarative charts (Vega-Lite) | You want a short chart grammar and interactive output. |
| 5 | Bokeh | Interactive web plots | You need large interactive plots and server apps. |

Dashboards and data apps:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Streamlit | Makes data apps from Python scripts | You need an internal dashboard with little code. |
| 2 | Dash | Makes dashboards on Plotly | You need production dashboards with callbacks. |
| 3 | Gradio | Makes web demos for ML models | You show an ML model to users. |

## 11. Notebooks and REPL

Notebooks:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | JupyterLab / Jupyter Notebook | Notebook environment | You explore data or show results step by step. |
| 2 | marimo | Reactive notebooks stored as `.py` files | You want notebooks that work with git and run as scripts. |

Shell:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | IPython | Interactive shell with history, autocomplete and magic commands | You need a better REPL than `python`. The Jupyter kernel (`ipykernel`) uses it. |

## 12. Machine learning

Classic ML (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | scikit-learn | Models, pipelines, metrics | You do ML on tabular data. |
| 2 | XGBoost | Gradient boosting | You need gradient-boosted trees on tabular data. |
| 3 | LightGBM | Gradient boosting, fast on large data | You have large tabular data sets. |
| 4 | CatBoost | Gradient boosting with native categorical features | Your data has many categorical columns. |

Deep learning:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | PyTorch | Deep learning framework | You do deep learning or research. |
| 2 | TensorFlow / Keras | Deep learning framework | You have existing TensorFlow code. Keras 3 also runs on PyTorch and JAX. |
| 3 | JAX | NumPy-like API with autodiff, JIT, GPU and TPU | You do research or build custom numeric models. |

Pretrained models and inference (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Hugging Face Transformers | Pretrained models (text, vision, audio) | You use pretrained open models. |
| 2 | ONNX Runtime (`onnxruntime`) | Runs ONNX models fast on CPU and GPU | You deploy a trained model without the training framework. |

Experiment tools (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | MLflow | Tracks experiments, stores models | You compare training runs or manage model versions. |
| 2 | Optuna | Hyperparameter search | You tune model parameters automatically. |

## 13. Natural language processing

Libraries (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | spaCy | Production NLP pipelines: tokens, entities, parsing | You process text in production. |
| 2 | NLTK | Classic NLP tools and corpora | You teach or learn NLP, or you need its corpora. |
| 3 | sentence-transformers | Text embeddings | You need semantic search or text similarity. |

## 14. LLM and AI applications

Official SDKs (select by provider):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | openai | OpenAI API SDK | You use OpenAI models or OpenAI-compatible servers (vLLM, Ollama). |
| 2 | anthropic | Claude API SDK | You use Claude models. |
| 3 | google-genai | Gemini API SDK | You use Gemini models. |

Protocol SDK:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | mcp | Model Context Protocol SDK | You build MCP servers or clients. |

Frameworks (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | LangChain / LangGraph | LLM chains, agents, integrations | You need many ready integrations. It adds abstraction layers. |
| 2 | LiteLLM | One API for many LLM providers | You want to change providers with few code changes. |
| 3 | LlamaIndex | Retrieval-augmented generation (RAG) | You index documents and retrieve them for LLMs. |
| 4 | Pydantic AI | Typed agent framework on Pydantic | You build agents with validated, typed output. |
| 5 | instructor | Structured output from LLMs into Pydantic models | You need typed data from LLM responses. |

Vector stores (select by store):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pgvector | Vector types for PostgreSQL drivers and SQLAlchemy | You already use PostgreSQL. |
| 2 | chromadb | Embedded vector database | You build a local prototype. |
| 3 | qdrant-client | Qdrant vector database client | You need a dedicated vector database. |

## 15. CLI and TUI

Stdlib first: `argparse`, `getpass`, `curses` (not on Windows).

CLI parsers:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Click | CLI framework with decorators | You build large CLIs or plugins, or the project already uses it. |
| 2 | Typer | Makes CLIs from type hints | You start a new CLI. It uses Click. |

Terminal output and interaction (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Rich | Colored output, tables, progress bars, tracebacks | People read the terminal output. |
| 2 | tqdm | Progress bars | You need loop progress with one line of code. |
| 3 | prompt_toolkit | Interactive prompts, REPLs | You need autocomplete and line editing. |
| 4 | Textual | Full TUI framework | You build interactive terminal applications. |
| 5 | questionary | Interactive menus and questions | You build simple wizards. It uses prompt_toolkit. |

## 16. Async, concurrency and distributed computing

Stdlib first: `asyncio`, `concurrent.futures`, `threading`, `multiprocessing`.

Event loops and parallel tools (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | AnyIO | Structured concurrency on asyncio or Trio | You write a library that must support both event loops. Starlette and HTTPX use it. |
| 2 | joblib | Parallel loops and disk caching | You have CPU-bound loops in data and ML code. |
| 3 | uvloop | Faster asyncio event loop (libuv) | You run high-throughput asyncio servers on Linux or macOS. |
| 4 | Trio | Async library with structured concurrency | You want strict structured concurrency. Fewer libraries support Trio than asyncio. |

Distributed computing (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | PySpark | Distributed dataframes and SQL on Apache Spark | You process data on a Spark cluster or on Databricks. |
| 2 | Ray | Distributed tasks, actors and ML workloads | You scale Python code or ML training to a cluster. |
| 3 | Dask | Parallel arrays, dataframes and task graphs | Your NumPy or pandas data is larger than memory, or you need more than one machine. |

## 17. Configuration

Stdlib first: `tomllib` (reads TOML, Python 3.11+), `configparser`, `os.environ`.

Formats and loaders (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | PyYAML | Reads and writes YAML | You must read YAML. Always use `yaml.safe_load`. |
| 2 | python-dotenv | Loads `.env` files into environment variables | You keep local development settings in a `.env` file. |
| 3 | pydantic-settings | Typed settings from environment variables and files | You build an app. It validates config at startup. |
| 4 | tomlkit / tomli-w | Edits TOML with comments / writes TOML | You must write TOML. tomlkit keeps comments. |
| 5 | ruamel.yaml | Reads and writes YAML, keeps comments | You edit YAML and must keep comments. |

## 18. Logging and observability

Stdlib first: `logging`.

Logging:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | structlog | Structured (JSON) logging | Your service sends logs to a log platform. |
| 2 | Loguru | Simple logging that works without configuration | You write scripts and small apps. Do not use it in libraries. |

Traces, metrics and errors (select by system):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | OpenTelemetry (`opentelemetry-api`, `opentelemetry-sdk`) | Traces, metrics and logs, vendor-neutral | You run distributed services. |
| 2 | sentry-sdk | Error tracking | You use Sentry. |
| 3 | prometheus-client | Prometheus metrics endpoint | You use Prometheus. |

## 19. Date, time, text and templates

Stdlib first: `datetime`, `zoneinfo` (install `tzdata` on Windows), `re`, `string`, `difflib`, `unicodedata`.

Date and time (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | python-dateutil | Parses dates in many formats, relative deltas | You parse dates in unknown formats or add months. |
| 2 | Pendulum / Arrow | Simpler datetime APIs | You want a simpler API than `datetime`. |
| 3 | pytz | Time zones | Legacy. Keep it in existing code only. For new code, use `zoneinfo`. |

Text (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | charset-normalizer | Finds the encoding of text | The file encoding is unknown. Requests uses it. |
| 2 | regex | Extended regular expressions | You need features that `re` does not have (Unicode properties, fuzzy match). |
| 3 | RapidFuzz | Fuzzy string matching, fast | You find strings that are almost the same, or you remove duplicates. |

Templates:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Jinja2 | Text and HTML templates | You make HTML, config files or emails from templates. |

## 20. File formats and documents

Stdlib first: `pathlib`, `csv`, `json`, `zipfile`, `tarfile`, `xml.etree`.

Office files (select by format):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | openpyxl | Reads and writes Excel `.xlsx` | You edit Excel files. pandas uses it to read and write `.xlsx` (optional dependency). |
| 2 | XlsxWriter | Writes Excel `.xlsx` fast | You only write Excel files, with charts and formats. |
| 3 | python-docx | Reads and writes Word `.docx` | You work with Word documents. |
| 4 | python-pptx | Reads and writes PowerPoint `.pptx` | You make slides from data. |

XML and HTML (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | lxml | Parses XML and HTML fast, XPath, XSLT | You have large or complex XML. |
| 2 | defusedxml | Parses XML safely | You parse XML from untrusted sources. Its last stable release (0.7.1) is from 2021. Also read the XML security notes in the stdlib docs. |

PDF reading and editing:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pypdf | Reads, splits and merges PDF (pure Python) | You do basic PDF operations. |
| 2 | PyMuPDF | Extracts text and images, renders pages, fast | You need accurate text extraction and speed. The license is AGPL or commercial. |
| 3 | pdfplumber | Extracts text and tables (MIT) | You extract tables and cannot use AGPL code. |

PDF creation:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | ReportLab | Makes PDF files from code | You make PDF reports. |
| 2 | WeasyPrint | Makes PDF files from HTML and CSS | You already have HTML templates. |

## 21. Web scraping and browser automation

Stdlib first: `html.parser`.

HTML parsing:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Beautiful Soup | Parses HTML, also incorrect HTML | You scrape static pages with Requests or HTTPX. |

Browser automation:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Playwright | Browser automation (Chromium, Firefox, WebKit) | You start new browser automation or test JavaScript pages. |
| 2 | Selenium | Browser automation (WebDriver) | You have existing test suites or use Selenium Grid. |

Crawling:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Scrapy | Crawling framework | You run large crawls with pipelines and rate control. |

## 22. Task queues, scheduling and workflows

Stdlib first: `sched`, `queue`. For simple schedules, use cron or systemd timers.

Task queues:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Celery | Distributed task queue (Redis or RabbitMQ broker) | You need background jobs. |
| 2 | RQ | Simple Redis task queue | Your small app needs background jobs. |
| 3 | Dramatiq | Task queue (Redis or RabbitMQ broker) | You need background jobs with less configuration than Celery. |

In-process scheduler:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | APScheduler | Runs periodic jobs in one process | You need periodic jobs in one app. |

Workflow orchestrators (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Apache Airflow | Workflow orchestration (DAGs) | Large teams run scheduled data pipelines. |
| 2 | Prefect / Dagster | Workflow orchestration in Python | You write pipelines as Python functions. |
| 3 | Temporal (`temporalio`) | Durable workflow engine | Long-running business workflows must continue after crashes. |

## 23. Security and cryptography

Stdlib first: `secrets`, `hashlib`, `hmac`, `ssl`.

Cryptography and authentication (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | cryptography | Encryption, keys, X.509, Fernet | You need cryptography. Do not write crypto primitives yourself. |
| 2 | PyJWT | Encodes and decodes JSON Web Tokens | You use JWT. Always set `algorithms=[...]` when you decode. |
| 3 | bcrypt / argon2-cffi | Hash passwords | You store passwords. Argon2id is the current recommendation. bcrypt accepts a maximum of 72 bytes. bcrypt version 5 and later give an error for longer passwords. |
| 4 | Authlib | OAuth 2.0 and OpenID Connect clients and servers | You add OAuth or OIDC login. |
| 5 | truststore | Uses the OS certificate store for TLS | You need the corporate or system CA certificates. |

Code and dependency scanning (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | pip-audit | Finds known vulnerabilities in dependencies | You run CI. |
| 2 | Bandit | Finds insecure code patterns | You scan for security problems. Ruff `S` rules include many of them. |

## 24. Performance and profiling

Stdlib first: `cProfile`, `timeit`, `tracemalloc`, `functools.cache`.

Profilers (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | py-spy | Sampling profiler, attaches to a running process | You profile production code without code changes. |
| 2 | pyinstrument | Call-stack profiler, low overhead | You need a readable profile of a script or a web request. |
| 3 | Scalene | CPU, memory and GPU profiler | You need a line-level profile with memory data. |
| 4 | memray | Memory profiler (Linux and macOS) | You look for memory leaks and peaks. |
| 5 | line_profiler | Line-by-line timing | You look for the slow line in one function. |

Compilers and native extensions (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Cython | Compiles Python-like code to C | You write C extensions or wrap C libraries. |
| 2 | Numba | JIT compiler for numeric Python | You have numeric loops on NumPy arrays. |
| 3 | maturin (+ PyO3) | Builds Python extensions in Rust | You need fast and memory-safe native extensions. maturin is the Python build tool. PyO3 is the Rust crate. |
| 4 | pybind11 / nanobind | Makes Python bindings for C++ code | You wrap C++ libraries. nanobind is smaller and faster. |

## 25. Documentation

Site generators:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Sphinx | Documentation generator (reST; Markdown with the myst-parser extension) | You write library API docs. |
| 2 | Zensical | Markdown documentation sites (successor to Material for MkDocs) | You start a new Markdown site. It is new. Examine its status first. |
| 3 | MkDocs + Material for MkDocs | Markdown documentation sites | Legacy. The project already uses it. MkDocs 1.x gets few updates. Material is in maintenance mode. The Material authors now develop Zensical. |

Plugins:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | mkdocstrings | API docs from docstrings for MkDocs | You use MkDocs. Examine Zensical support before you depend on it. |

## 26. General utilities

Stdlib first: `itertools`, `functools`, `collections`, `contextlib`.

Utilities (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | psutil | CPU, memory, disk and process data | You write system monitoring scripts. |
| 2 | platformdirs | OS-specific user data and config paths | Your app stores user files. |
| 3 | tenacity | Retries with backoff | You retry network calls and operations that sometimes fail. |
| 4 | cachetools | TTL and LRU caches | You need cache expiry. `functools` has no TTL. |
| 5 | more-itertools | Extra iterator tools (`chunked`, `windowed`) | You need more than `itertools`. |
| 6 | humanize | Readable numbers, sizes and times | You show values to users ("3 minutes ago", "1.2 MB"). |

## 27. Cloud and infrastructure

Cloud SDKs (select by provider):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | boto3 | AWS SDK | You use AWS. |
| 2 | google-cloud-* | Google Cloud SDKs (one package for each service) | You use Google Cloud. |
| 3 | azure-* | Azure SDKs (one package for each service) | You use Azure. |

Platform API clients (select by platform):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | kubernetes | Official Kubernetes API client | You automate Kubernetes clusters. |
| 2 | docker | Docker Engine API client | You automate containers from Python. |

Infrastructure tools (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Ansible | Configuration management, written in Python | You configure servers. Use it as a tool, not as a library. |
| 2 | Pulumi | Infrastructure as code in Python | You want IaC in Python, not in HCL. |

## 28. GUI

Stdlib first: `tkinter`.

Qt bindings:

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | PySide6 | Qt 6 bindings (LGPL), official Qt for Python | You build full desktop apps. |
| 2 | PyQt6 | Qt 6 bindings (GPL or commercial) | You have existing PyQt code. |

Other toolkits (select by target):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | NiceGUI | Browser-based UI from Python | You need a web UI for a tool or a device. |
| 2 | Kivy | Touch and mobile UI | You build Android, iOS or touch apps. |
| 3 | Flet | Flutter-based UI in Python | You want desktop, web and mobile from one code base. |
| 4 | Dear PyGui | GPU-based GUI on Dear ImGui | You build tools with fast real-time plots. |

## 29. Images, media and games

Libraries (select by job):

| # | Library | Purpose | Use it when |
|---|---|---|---|
| 1 | Pillow | Opens, edits and saves images | You work with image files. |
| 2 | OpenCV (`opencv-python`) | Computer vision, video | You need video, feature detection or camera input. On servers, install `opencv-python-headless`. |
| 3 | scikit-image | Image processing algorithms | You do scientific image analysis on NumPy arrays. |
| 4 | imageio | Reads and writes many image and video formats | You need simple image and video I/O. |
| 5 | PyAV (`av`) | FFmpeg bindings for audio and video | You decode, encode or cut audio and video. For simple jobs, call the `ffmpeg` CLI with `subprocess`. |
| 6 | pygame-ce / pygame | 2D games and multimedia | You build 2D games. pygame-ce is the community fork with more frequent releases. |
| 7 | soundfile / librosa | Reads and writes audio files / analyzes audio | You process audio data as NumPy arrays. |
