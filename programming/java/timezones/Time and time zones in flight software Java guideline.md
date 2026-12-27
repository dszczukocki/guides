# Time and time zones in flight software: Java guideline

25 Dec 2026 · @Den

## Contents

- [Why time zones are important](#why-time-zones-are-important)
- [Aviation time terms](#aviation-time-terms)
- [Select the correct class](#select-the-correct-class)
- [Code standards](#code-standards)
  - [Code 1: Get the current time from an injected source](#code-1-get-the-current-time-from-an-injected-source)
  - [Code 2: Calculate block time](#code-2-calculate-block-time)
  - [Code 3: Convert a local time that has no offset](#code-3-convert-a-local-time-that-has-no-offset)
  - [Code 4: Keep a future local departure](#code-4-keep-a-future-local-departure)
  - [Code 5: Show local time](#code-5-show-local-time)
  - [Code 6: Read a time from a message](#code-6-read-a-time-from-a-message)
  - [Code 7: Read DOF and EOBT from a flight plan](#code-7-read-dof-and-eobt-from-a-flight-plan)
  - [Code 8: Read the time of a METAR](#code-8-read-the-time-of-a-metar)
  - [Code 9: Write to and read from PostgreSQL](#code-9-write-to-and-read-from-postgresql)
  - [Code 10: Examine the version of the time zone data](#code-10-examine-the-version-of-the-time-zone-data)
  - [Code 11: Read a time from the period of a TAF](#code-11-read-a-time-from-the-period-of-a-taf)
  - [Code 12: Calculate the same local departure on a different day](#code-12-calculate-the-same-local-departure-on-a-different-day)
- [Architecture standards](#architecture-standards)
- [Traps and limits](#traps-and-limits)
  - [Do not use this code](#do-not-use-this-code)
  - [Limits of java.time](#limits-of-javatime)
- [Code review checklist](#code-review-checklist)
- [Verification record](#verification-record)
  - [Open items](#open-items)

## Why time zones are important

An incorrect time zone gives an incorrect time. Then a crew, a controller, or a system can use incorrect flight data.

- Aviation uses Coordinated Universal Time (UTC). [ICAO Annex 2, 3.5](https://www.bazl.admin.ch/dam/bazl/en/dokumente/Fachleute/Regulationen_und_Grundlagen/icao-annex/icao_annex_2_rulesoftheair.pdf.download.pdf/icao_annex_2_rulesoftheair.pdf) and [SERA.3401](https://regulatorylibrary.caa.co.uk/923-2012/Content/Regs/01050_SERA3401_General.htm) specify UTC for flight operations.
- Passengers and airport personnel use local time. Your software must convert between UTC and local time correctly.
- Governments change time zone rules. British Columbia moved to permanent UTC-07:00 in March 2026 ([IANA release 2026b](https://www.iana.org/time-zones/releases/2026b)).

**Example:** A flight leaves Vancouver at 10:00 local time on 1 December 2026. The correct time is 17:00 UTC. Software with the old time zone rules calculates 18:00 UTC. The error is one hour.

**Primary rule:** Use `Instant` for an event that occurred. Keep a future local time as a local time, with its time zone and its offset.

**Scope:** Java 17 or later. This guideline does not replace your safety assessment or the approval of your aviation authority.

## Aviation time terms

| Term | Meaning | Effect on your code |
| --- | --- | --- |
| UTC, Zulu, Z | The time reference for aviation operations | `10:15Z` is 10:15 UTC |
| SOBT, EOBT, AOBT | Scheduled, estimated, and actual off-block time. The aircraft leaves its parking position. | This is not the take-off time |
| ATOT, ALDT | Actual take-off time and actual landing time | The time in the air is ALDT minus ATOT |
| SIBT, AIBT | Scheduled and actual in-block time. The aircraft arrives at its parking position. | Block time is AIBT minus AOBT |
| Flight time (EASA) | The time from the first movement from the parking position until the aircraft stops at its parking position and all engines are off | This is not the time in the air. It can be different from block time. |
| DOF | Date of flight in a flight plan, in the format `YYMMDD` | The EOBT in a flight plan has no date. Use DOF with it. A flight plan can have no DOF. |
| METAR | An airport weather report. Its time is `DDHHMMZ`. | The time has no month and no year |
| TAF | An airport weather forecast. Its period has days and hours, but no month and no year. The period can end at hour 24. | `LocalTime` does not accept hour 24 |
| Local night (EASA) | 8 hours between 22:00 and 08:00 local time | Crew rest rules use local time, not UTC. The correct local time is not always the local time of the current airport. |

Sources: [ICAO definitions of airport times](https://www.icao.int/ru/filebrowser/download/27408?fid=27408), [Cirium definition of block time](https://www.cirium.com/?p=8270), [ICAO Doc 4444](https://ibs.rlp.cz/ext/aktuality/Doc4444.pdf), [ICAO APAC flight plan guidance](https://www.icao.int/sites/default/files/sp-files/APAC/Documents/edocs/FPL_Guidance_ver5.pdf), [FAA AIM 7-1](https://www.faa.gov/air_traffic/publications/atpubs/aim_html/chap7_section_1.html), [EASA ORO.FTL.105](https://www.easa.europa.eu/en/document-library/easy-access-rules/online-publications/easy-access-rules-air-operations?page=32).

## Select the correct class

`Instant` is one point in time. It has no time zone and no calendar fields. Use it as the default, but not for all time data.

| Flight data | Class | Reason |
| --- | --- | --- |
| Actual event: AOBT, ATOT, ALDT, AIBT, position report | `Instant` | The event occurred at one point in time |
| EOBT from a flight plan | `Instant` | The source gives UTC. Convert it immediately (Code 7). |
| Future departure or arrival that the source gives in local time | `LocalDateTime` + `ZoneId` + `ZoneOffset` | Time zone rules can change before the flight (Code 4) |
| Same local departure time on the next days | `LocalDateTime.plusDays(days)` | Then Code 12 finds a local time that does not occur or that occurs two times |
| Time on an airport screen or a ticket | `ZonedDateTime` | People read local time (Code 5) |
| Local night and other crew rest rules | `ZonedDateTime` | The rule can use the time zone to which the body of the crew member is adapted. Get the correct time zone from your compliance team. |
| Time of an event in a message or a database | `OffsetDateTime` | The value contains its offset (Code 6 and Code 9) |
| Block time, duty period, elapsed time | `Duration` | Calculate it between two `Instant` values (Code 2) |
| Date of flight | `LocalDate` | Also record if the date is a UTC date or a local date |
| Timeout in one Java process | `System.nanoTime()` | The system clock can move back |

**Example for the date of flight:** 23:30 on 25 December 2026 in Vancouver is 06:30 UTC on 26 December. The two dates are correct, but they are different.

## Code standards

Each snippet compiled and passed its tests. Do not change the time logic in the snippets. `FlightTimes` is the class that contains the static methods.

The snippets use `java.time`, `java.util`, `java.sql`, and their subpackages. Code 4 also uses `import static java.util.Objects.requireNonNull;`.

### Code 1: Get the current time from an injected source

Give an `InstantSource` to each class that uses the current time. Do not call `Instant.now()` in domain code.

```java
public final class OffBlockRecorder {
    private final InstantSource timeSource;

    public OffBlockRecorder(InstantSource timeSource) {
        this.timeSource = Objects.requireNonNull(timeSource);
    }

    public Instant recordOffBlock() {
        return timeSource.instant();
    }
}
```

A test can then set the time: `InstantSource.fixed(Instant.parse("2026-12-25T10:15:30Z"))`. In production, use `InstantSource.system()`.

### Code 2: Calculate block time

Calculate a duration only between two `Instant` values.

```java
static Duration blockTime(Instant offBlock, Instant inBlock) {
    if (inBlock.isBefore(offBlock)) {
        throw new IllegalArgumentException("In-block time is before off-block time");
    }
    return Duration.between(offBlock, inBlock);
}
```

A flight leaves Warsaw at 23:30 on 24 October 2026 and returns at 03:30 local time on 25 October. The correct block time is 5 hours. A calculation with `LocalDateTime` gives 4 hours, because the clocks move back that night.

### Code 3: Convert a local time that has no offset

Do not accept a local time that has zero or two valid offsets.

- **Two offsets:** The local time occurs two times. Ask the source for the offset. Then use Code 4.
- **Zero offsets:** The local time does not occur. Ask the source for a correct local time. An offset does not correct this error.

```java
static Instant toInstantStrict(LocalDateTime local, ZoneId airportZone) {
    List<ZoneOffset> offsets = airportZone.getRules().getValidOffsets(local);
    if (offsets.size() != 1) {
        throw new DateTimeException(
            local + " has " + offsets.size() + " valid offsets in " + airportZone);
    }
    return local.toInstant(offsets.get(0));
}
```

In Warsaw, 02:30 on 29 March 2026 does not occur. 02:30 on 25 October 2026 occurs two times.

### Code 4: Keep a future local departure

Keep the local time, the time zone, and the offset. Calculate the `Instant` again before each use.

```java
public record LocalDeparture(LocalDateTime localOffBlock, ZoneId airportZone, ZoneOffset offset) {

    public LocalDeparture {
        requireNonNull(localOffBlock);
        requireNonNull(airportZone);
        requireNonNull(offset);
    }

    // Use this method when the source gives no offset.
    public static LocalDeparture of(LocalDateTime localOffBlock, ZoneId airportZone) {
        Instant instant = FlightTimes.toInstantStrict(localOffBlock, airportZone); // Code 3
        ZoneOffset offset = airportZone.getRules().getOffset(instant);
        return new LocalDeparture(localOffBlock, airportZone, offset);
    }

    public Instant toInstant() {
        // Throws DateTimeException if the offset is not valid in the current time zone data.
        return ZonedDateTime.ofStrict(localOffBlock, offset, airportZone).toInstant();
    }
}
```

If the source gives the offset, use the constructor. Then call `toInstant()` immediately. This finds an offset that is not valid for the local time.

If the local time occurs two times, the two offsets are valid. Then this check cannot find an incorrect offset.

Use the same structure for a future arrival.

If new time zone rules make the offset incorrect, `ofStrict` throws an exception. Then a person must make a decision about the flight. For 10:00 on 1 December 2026 in Vancouver, the old offset `-08:00` causes this exception.

### Code 5: Show local time

Always show the offset and the time zone.

```java
private static final DateTimeFormatter AIRPORT_TIME =
    DateTimeFormatter.ofPattern("uuuu-MM-dd HH:mm xxx '['VV']'", Locale.ROOT);

static String formatForAirport(Instant instant, ZoneId airportZone) {
    return AIRPORT_TIME.format(instant.atZone(airportZone));
}
```

The result for Warsaw is `2026-12-25 11:15 +01:00 [Europe/Warsaw]`.

### Code 6: Read a time from a message

Accept only a time that has an offset.

```java
static Instant parseWithOffset(String text) {
    return OffsetDateTime.parse(text).toInstant();
}
```

This code accepts `2026-12-25T10:15:00Z` and `2026-12-25T11:15:00+01:00`. It does not accept `2026-12-25T11:15:00`.

### Code 7: Read DOF and EOBT from a flight plan

Use `ResolverStyle.STRICT` for each format that you make.

```java
private static final DateTimeFormatter DOF =
    DateTimeFormatter.ofPattern("uuMMdd", Locale.ROOT)
        .withResolverStyle(ResolverStyle.STRICT);
private static final DateTimeFormatter EOBT =
    DateTimeFormatter.ofPattern("HHmm", Locale.ROOT)
        .withResolverStyle(ResolverStyle.STRICT);

static Instant parseEobt(String dateOfFlight, String offBlockTime) {
    LocalDate date = LocalDate.parse(dateOfFlight, DOF);
    LocalTime time = LocalTime.parse(offBlockTime, EOBT);
    return date.atTime(time).toInstant(ZoneOffset.UTC);
}
```

The default style changes 30 February 2026 to 28 February 2026 and gives no error.

This code accepts all years from 2000 to 2099. Also make sure that the EOBT is in the period that your flight plan interface permits.

A flight plan can have no DOF. Do not use the date of today automatically. Get the rule from the owner of the flight plan interface. If a delay moves the EOBT past 00:00 UTC, the DOF must also change ([ICAO APAC guidance, 8.4](https://www.icao.int/sites/default/files/sp-files/APAC/Documents/edocs/FPL_Guidance_ver5.pdf)).

**\[UNCERTAIN\]** This code uses DOF as a UTC date. Refer to open item 2.

### Code 8: Read the time of a METAR

Find the month and the year from the time when you received the report. Do not use the time when you process the report.

```java
private static final Pattern DAY_TIME = Pattern.compile("([0-9]{2})([0-9]{2})([0-9]{2})Z");

static Instant parseDayTime(String group, Instant received, Duration maxAge, Duration maxAhead) {
    Matcher m = DAY_TIME.matcher(group);
    if (!m.matches()) {
        throw new DateTimeException("Incorrect date-time group: " + group);
    }
    LocalTime time = LocalTime.of(Integer.parseInt(m.group(2)), Integer.parseInt(m.group(3)));
    Duration timeOfDay = Duration.between(LocalTime.MIDNIGHT, time);
    return findMatch(Integer.parseInt(m.group(1)), timeOfDay, received, maxAge, maxAhead);
}

// Finds the only month in which the day and the time are near the reference time.
static Instant findMatch(int day, Duration timeOfDay, Instant reference,
        Duration maxBefore, Duration maxAfter) {
    if (maxBefore.isNegative() || maxAfter.isNegative()
            || maxBefore.plus(maxAfter).compareTo(Duration.ofDays(28)) >= 0) {
        throw new IllegalArgumentException("Incorrect limits");
    }
    Instant earliest = reference.minus(maxBefore);
    Instant latest = reference.plus(maxAfter);
    YearMonth month = YearMonth.from(reference.atOffset(ZoneOffset.UTC));
    return Stream.of(month.minusMonths(1), month, month.plusMonths(1))
        .filter(m -> m.isValidDay(day))
        .map(m -> m.atDay(day).atStartOfDay(ZoneOffset.UTC).toInstant().plus(timeOfDay))
        .filter(t -> !t.isBefore(earliest) && !t.isAfter(latest))
        .findFirst()
        .orElseThrow(() -> new DateTimeException("Day " + day + " is not near " + reference));
}
```

A report `312355Z` that you receive at 00:03 UTC on 1 January 2027 is from 31 December 2026.

`maxAge` is the maximum age of a report. `maxAhead` is the maximum time that a report can be ahead of your clock. Your team must set the two values. Refer to open item 3.

The code does not accept a sum of 28 days or more. The same day number can occur again after 28 days.

### Code 9: Write to and read from PostgreSQL

Use a `TIMESTAMP WITH TIME ZONE` column and `OffsetDateTime`.

```java
static void writeOffBlock(PreparedStatement insert, int index, Instant offBlock)
        throws SQLException {
    OffsetDateTime value = offBlock.truncatedTo(ChronoUnit.MICROS).atOffset(ZoneOffset.UTC);
    insert.setObject(index, value);
}

static Optional<Instant> readOffBlock(ResultSet rows, String column) throws SQLException {
    OffsetDateTime value = rows.getObject(column, OffsetDateTime.class);
    return Optional.ofNullable(value).map(OffsetDateTime::toInstant);
}
```

The PostgreSQL driver does not accept `Instant` ([driver documentation](https://jdbc.postgresql.org/documentation/query/)). PostgreSQL rounds to microseconds, thus the code removes the nanoseconds first.

Use this code only for events. Refer to A8 for a future local departure.

**\[UNCERTAIN\]** This code had no test with the PostgreSQL driver. Refer to open item 1.

### Code 10: Examine the version of the time zone data

Do this check before you release the software. Do it again at startup.

```java
static boolean isApprovedTimeZoneData(String approvedVersion) {
    return ZoneRulesProvider.getVersions("Europe/Warsaw").lastKey().equals(approvedVersion);
}
```

An example of a version is `2026f`. If the result is `false`, send an alarm. Your safety assessment must specify if the application can continue. A Java update can also change the time zone data. Thus, an automatic stop can stop all servers at the same time.

### Code 11: Read a time from the period of a TAF

Read the issue time of the TAF with Code 8. Find the month and the year from the issue time. Do not use the date of today.

```java
private static final Pattern DAY_HOUR = Pattern.compile("([0-9]{2})([0-9]{2})");

static Instant parseTafTime(String dayHour, Instant issued, Duration maxBefore, Duration maxAfter) {
    Matcher m = DAY_HOUR.matcher(dayHour);
    if (!m.matches() || Integer.parseInt(m.group(2)) > 24) {
        throw new DateTimeException("Incorrect TAF time: " + dayHour);
    }
    Duration timeOfDay = Duration.ofHours(Integer.parseInt(m.group(2)));
    return findMatch(Integer.parseInt(m.group(1)), timeOfDay, issued, maxBefore, maxAfter);
}
```

The period `0918/1024` has two times. For a TAF that has the issue time 9 December 2026, `1024` gives `2026-12-11T00:00:00Z`. Hour 24 is the end of the day. Your team must set the two limits. Refer to open item 3.

### Code 12: Calculate the same local departure on a different day

Add the days to the `LocalDateTime` of the first departure. Always start from the first departure.

```java
static LocalDeparture departureAfterDays(LocalDateTime firstDeparture, int days, ZoneId airportZone) {
    return LocalDeparture.of(firstDeparture.plusDays(days), airportZone);
}
```

For a departure at 02:30 on 28 March 2026 in Warsaw, `days = 1` causes an exception. 02:30 does not occur on 29 March. `days = 2` gives 02:30 on 30 March.

## Architecture standards

Convert time at the system boundary. Use `Instant` for events in the domain core. A2 gives the exceptions.

![Diagram: Convert time at the boundary, and use Instant in the domain core (Time conversion in the system: input, domain core, and output)](images/time-conversion-architecture.png)

+ Input boundary
  + Message with an offset
  + Flight plan: DOF, EOBT
  + METAR and TAF times
  + Local time of an airport
  + Incorrect data stops here
+ Domain core (highlighted)
  + Instant for events
  + Duration for block time
  + InstantSource for the clock
  + LocalDeparture for plans
  + No default time zone
+ Output boundary
  + Message: UTC with Z
  + Event: OffsetDateTime
  + Screen: ZonedDateTime
  + Plan: local time, zone, offset
  + Always show the offset
+ Approved airport data (ZoneId) and one approved version of time zone data
+ Input boundary → Domain core
+ Domain core → Output boundary
+ Approved airport data (ZoneId) and one approved version of time zone data → Input boundary
+ Approved airport data (ZoneId) and one approved version of time zone data → Domain core
+ Approved airport data (ZoneId) and one approved version of time zone data → Output boundary

| ID | Decision | Reason | Evidence |
| --- | --- | --- | --- |
| A1 | Use `Instant` for all events in the domain core. | Aviation operations use UTC. | [ICAO Annex 2, 3.5.1](https://www.bazl.admin.ch/dam/bazl/en/dokumente/Fachleute/Regulationen_und_Grundlagen/icao-annex/icao_annex_2_rulesoftheair.pdf.download.pdf/icao_annex_2_rulesoftheair.pdf) |
| A2 | Convert time at the system boundary. The exceptions in the domain core are `LocalDeparture`, crew rest rules, and local schedules. These always use a specified `ZoneId`. | Then most of the conversions are in one layer. | Design decision |
| A3 | Keep a future local departure as local time, `ZoneId`, and `ZoneOffset`. | A new rule for the time zone changes the UTC time. | Design decision, Code 4, [RFC 9557, 1.2](https://rfc-editor.org/rfc/rfc9557.html) (rules can change) |
| A4 | Get the `ZoneId` from approved airport data. Use the ICAO location indicator as the key. | One country can have many time zones. Toronto is UTC-05:00 and Vancouver is UTC-07:00 in December 2026. | Design decision, test of the two offsets |
| A5 | Inject `InstantSource`. | Tests can set the time. | [Java documentation](https://docs.oracle.com/en/java/javase/21/docs/api///java.base/java/time/InstantSource.html), Code 1 |
| A6 | Synchronize each system clock to UTC. Monitor the error. | Java does not guarantee the accuracy of the system clock. Data link time must be accurate to 1 second of UTC. | [Java documentation](https://docs.oracle.com/en/java/javase/21/docs/api///java.base/java/time/InstantSource.html), [SERA.3401(c)](https://regulatorylibrary.caa.co.uk/923-2012/Content/Regs/01050_SERA3401_General.htm) |
| A7 | Use one approved version of time zone data in Java, the database, and the operating system. Monitor the IANA releases. Approve and install a new version before its new rules start. Then calculate all future departures again with Code 4. | Each of them can have its own copy. Code 10 examines only Java. Examine the other copies separately. Code 10 cannot find an approved version that is too old. A change can come quickly: [IANA release 2026f](https://www.iana.org/time-zones/releases) came 5 days before a change in Cuba. | Design decision |
| A8 | In PostgreSQL, keep events in `TIMESTAMP WITH TIME ZONE`. Keep a `LocalDeparture` in three columns: `TIMESTAMP WITHOUT TIME ZONE`, `ZoneId`, and offset. | PostgreSQL keeps only the UTC value of an event. If you keep only the UTC value of a plan, new rules change its local time. | [PostgreSQL documentation](https://www.postgresql.org/docs/current/datatype-datetime.html), test |
| A9 | Send each event with `Z`. Do not accept a time that has no offset. There are two exceptions: a specified UTC time, and the local time of a specified airport. For the local time, use Code 3 or Code 4. | The receiver cannot know the correct offset. | Design decision, Code 6 (input only) |
| A10 | Do not accept incorrect time data. Do not correct it automatically. Send an alarm. A person must make the decision. | Java can change the time and give no error. One incorrect report must not stop the other data. | Design decision, Code 3, Code 7 |
| A11 | Do all time tests with a minimum of four default time zones: `UTC`, `Pacific/Kiritimati`, `Pacific/Pago_Pago`, and `Europe/Warsaw`. Include 02:30 on 29 March 2026 as a local time. | These tests help you to find code that uses the default time zone. The clocks change only in the last of these time zones. | Design decision, test |

Use the JVM option `-Duser.timezone` to set the default time zone for A11.

“Design decision” identifies a rule that has no external source. Your software architect must approve these rules.

## Traps and limits

### Do not use this code

| Do not use | Result | Use |
| --- | --- | --- |
| `LocalDateTime` for an event | The value has no offset, thus it is not one point in time | `Instant` |
| `LocalDateTime.now()`, `ZoneId.systemDefault()` | The result changes with the server configuration | `InstantSource` and a `ZoneId` from airport data |
| `local.atZone(zone)` for input data | Java changes 02:30 to 03:30 on 29 March 2026 in Warsaw. It selects the first of the two times on 25 October 2026. | Code 3 or Code 4 |
| `ZonedDateTime.plusDays(1)` for a local schedule | From 02:30 on 28 March 2026 in Warsaw, the result is 03:30 on 29 March and gives no error. If you add one more day, the time stays at 03:30. | Code 12 |
| `instant.plus(1, ChronoUnit.DAYS)` for a local schedule | It adds 24 hours. The local time changes when the clocks change. | Code 12 |
| `Date`, `Calendar`, `SimpleDateFormat` | They use the default time zone of the server when you do not specify a time zone | `java.time`. For `java.sql.Date`, use `toLocalDate()`. Convert the other old values with `date.toInstant()`. |
| `java.sql.Timestamp` | `toString()` shows 10:15 UTC as 03:15 on a server in Vancouver. `valueOf()` can change 02:30 to 03:30. | Code 5 and Code 9 |
| `TimeZone.getTimeZone("Europe/Warsw")` | The incorrect name gives GMT and no error | `ZoneId.of()`. It throws an exception. |
| `ZoneId.of("Etc/GMT+2")` | The offset is UTC-02:00, not UTC+02:00 | A region, for example `Europe/Warsaw` |
| `EST`, `IST` | `ZoneId.of()` throws an exception on JDK 21. An abbreviation can also have more than one meaning. | A region, for example `America/New_York` |
| `ZonedDateTime.equals()` to compare events | The result is `false` for the same instant in two time zones | `Instant.equals()` or `isEqual()` |
| Text with an offset for a PostgreSQL `TIMESTAMP WITHOUT TIME ZONE` column | PostgreSQL ignores the offset and gives no error | `TIMESTAMP WITH TIME ZONE` |

### Limits of java.time

- **Leap seconds:** The time scale of `Instant` has 86,400 seconds in each UTC day. `Instant.parse` changes `23:59:60Z` to `23:59:59Z` and gives no error. Code 6 throws an exception for this value. From 20 May 2027, UTC will have no new leap seconds ([Scientific American](https://www.scientificamerican.com/article/scientists-vote-to-end-leap-seconds-redefining-how-the-world-keeps-time/)).
- **System clock:** [Java does not guarantee](https://docs.oracle.com/en/java/javase/21/docs/api//java.base/java/time/Instant.html) that the system clock always moves forward. Use [`System.nanoTime()`](https://docs.oracle.com/en/java/javase/21/docs/api/java.base/java/lang/System.html) for timeouts.
- **GPS time:** GPS time is not UTC. GPS time is 18 seconds ahead of UTC ([US Naval Observatory](https://www.cnmoc.usff.navy.mil/Our-Commands/United-States-Naval-Observatory/Precise-Time-Department/Global-Positioning-System/GPS-Timing-Data-and-Information/), [IERS Bulletin C 72](https://lists.iana.org/hyperkitty/list/tz@iana.org/thread/QXCI2R2IOCR6XHSWBBTYXXE4WT2LEY3R/)). Ask the owner of the source which of the two times it gives.
- **Months and years:** You cannot add them to an `Instant`. Add them to a `LocalDateTime`. Then use Code 3. In 2026, Java changes 31 January plus 1 month to 28 February.
- **Start of a day:** Use `date.atStartOfDay(zone)`. In Cairo, 24 April 2026 starts at 01:00.
- **Length of a day:** A local day can have less than or more than 24 hours. When the clocks change, it is 23 or 25 hours in Warsaw. On Lord Howe Island, it is 23.5 or 24.5 hours.
- **EASA local day:** The rule tells you that a local day has 24 hours. A calendar day can have a different length. Get a decision from your compliance team.
- **Time with no date:** Some messages give only hours and minutes. Get the rule for the date from the specification of the message. Do not use the date of today automatically.

## Code review checklist

- [ ] Each event is an `Instant`.
- [ ] Each future local departure or arrival has a `ZoneId` and a `ZoneOffset`, also in the database and in messages.
- [ ] Each `ZoneId` comes from approved airport data.
- [ ] No code uses the default time zone.
- [ ] No domain code calls `Instant.now()`.
- [ ] No local schedule uses `ZonedDateTime.plusDays`.
- [ ] Each parser is strict. It accepts only a time with an offset, a specified UTC time, or the local time of a specified airport.
- [ ] Each duration is between two `Instant` values.
- [ ] Each local time on a screen shows its offset and its time zone.
- [ ] Crew rest code uses the time zone that the compliance team specified.
- [ ] Incorrect time data causes an alarm, and does not stop other data.
- [ ] Tests include a local time that does not occur and a local time that occurs two times.
- [ ] Tests include a flight that continues through midnight UTC on the last day of a month.
- [ ] The application examines the version of the time zone data at startup.
- [ ] A specified person monitors the IANA releases of time zone data.

## Verification record

Claude (AI) wrote the guideline and did these tests on 25 December 2026. Two other Claude agents examined it independently, one after the other. The corrections after the second review had checks only by the author. These reviews do not replace a review by a qualified engineer. Do the tests again before you use the code.

The tests used OpenJDK 21.0.13.1 with time zone data 2026f. All checks passed in 8 configurations, with 8 default time zones and 3 locales.

| Item | Check |
| --- | --- |
| Code 3 | All 604 time zones in Java, each 15 minutes of 2026. A different calculation with the same Java time zone rules gives the expected result. |
| Code 7 | Each date from 2000 to 2099, each minute of one day, 8 incorrect inputs, and a DOF of `null` |
| Code 8 | Each hour from 2024 to 2028 as the receive time. The report times are from 12 hours 10 minutes before to 20 minutes after. |
| Code 11 | Each hour from 2024 to 2028 as the issue time. The TAF times are from 1 day before to 2 days after. |
| Other snippets | Examples of correct inputs, incorrect inputs, and limit values |
| Java results in this guideline | One automatic check for each result |
| Quality of the tests | 46 errors put into the snippets, one at a time. The tests found all 46. |
| PostgreSQL behavior | An SQL script on PostgreSQL 16.16 |
| Java 17 | Compiled for Java 17, but not run on Java 17 |

### Open items

Do not use the related code in production before you close these items.

1. **\[UNCERTAIN\] Code 9:** The tests used a simulated JDBC interface, not the PostgreSQL driver. Do an integration test with your driver.
2. **\[UNCERTAIN\] Code 7:** The ICAO APAC guidance changes the DOF at 00:00 UTC. This tells us that DOF is probably a UTC date, but no source gives this rule clearly. Get confirmation from the owner of the flight plan interface.
3. **Code 8 and Code 11:** Your team must set the limits. These values were only examples in the tests: 12 hours and 10 minutes for Code 8, and 1 day and 2 days for Code 11.
4. **\[UNCERTAIN\] Language:** The reviews examined the sentence length and some grammar rules of ASD-STE100. No person or tool compared each word with the official Issue 9 dictionary. Do this before you release the guideline.
5. **\[UNCERTAIN\] Java versions:** The code did not run on Java 17 or on versions after 21. Do the tests on your Java version.
