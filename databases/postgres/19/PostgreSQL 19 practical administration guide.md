# PostgreSQL 19 practical administration guide

25 Dec 2026 · @Den

This guide gives procedures for the usual tasks and incidents of a production PostgreSQL 19 system. PostgreSQL 19.0 became available on 19 November 2026.

## Contents

- [1 Use of this guide](#1-use-of-this-guide)
  - [1.1 Example system](#11-example-system)
  - [1.2 Conventions](#12-conventions)
  - [1.3 Safety rules](#13-safety-rules)
- [2 Changes in PostgreSQL 19 that have an effect on operations](#2-changes-in-postgresql-19-that-have-an-effect-on-operations)
  - [2.1 Changes that can break an upgrade or an application](#21-changes-that-can-break-an-upgrade-or-an-application)
  - [2.2 New functions that make operations easier](#22-new-functions-that-make-operations-easier)
- [3 Upgrade a production cluster to PostgreSQL 19](#3-upgrade-a-production-cluster-to-postgresql-19)
  - [3.1 Select the method](#31-select-the-method)
  - [3.2 Examine the old cluster](#32-examine-the-old-cluster)
  - [3.3 Prepare the new cluster](#33-prepare-the-new-cluster)
  - [3.4 Do the upgrade](#34-do-the-upgrade)
  - [3.5 Complete the upgrade](#35-complete-the-upgrade)
  - [3.6 Go back to the old version](#36-go-back-to-the-old-version)
- [4 Configure a new production server](#4-configure-a-new-production-server)
  - [4.1 Write the configuration](#41-write-the-configuration)
  - [4.2 Calculate the important values](#42-calculate-the-important-values)
  - [4.3 Use huge pages](#43-use-huge-pages)
  - [4.4 Know the I/O workers](#44-know-the-io-workers)
- [5 Control access](#5-control-access)
  - [5.1 Make roles for each task](#51-make-roles-for-each-task)
  - [5.2 Permit connections only from known networks](#52-permit-connections-only-from-known-networks)
  - [5.3 Move from MD5 to SCRAM](#53-move-from-md5-to-scram)
  - [5.4 Encrypt connections](#54-encrypt-connections)
- [6 Back up the cluster and recover data](#6-back-up-the-cluster-and-recover-data)
  - [6.1 Select the backup methods](#61-select-the-backup-methods)
  - [6.2 Archive the WAL files](#62-archive-the-wal-files)
  - [6.3 Make full and incremental backups](#63-make-full-and-incremental-backups)
  - [6.4 Recover a dropped table](#64-recover-a-dropped-table)
  - [6.5 Do a restore test each month](#65-do-a-restore-test-each-month)
  - [6.6 Remove old backups](#66-remove-old-backups)
  - [6.7 Restore production on a new server](#67-restore-production-on-a-new-server)
- [7 Operate a standby and do a failover](#7-operate-a-standby-and-do-a-failover)
  - [7.1 Make a standby](#71-make-a-standby)
  - [7.2 Monitor the standby](#72-monitor-the-standby)
  - [7.3 Do an emergency failover](#73-do-an-emergency-failover)
  - [7.4 Use the old primary as the new standby](#74-use-the-old-primary-as-the-new-standby)
  - [7.5 Read your own data from a standby](#75-read-your-own-data-from-a-standby)
  - [7.6 Do a planned switchover](#76-do-a-planned-switchover)
  - [7.7 Prevent the loss of committed transactions](#77-prevent-the-loss-of-committed-transactions)
- [8 Move a database with logical replication](#8-move-a-database-with-logical-replication)
  - [8.1 Know the limits](#81-know-the-limits)
  - [8.2 Move from an older version to 19](#82-move-from-an-older-version-to-19)
  - [8.3 Do the cutover](#83-do-the-cutover)
  - [8.4 Publish only some tables](#84-publish-only-some-tables)
  - [8.5 Keep logical replication after a failover](#85-keep-logical-replication-after-a-failover)
- [9 Control vacuum, bloat and wraparound](#9-control-vacuum-bloat-and-wraparound)
  - [9.1 Find the tables that autovacuum must process](#91-find-the-tables-that-autovacuum-must-process)
  - [9.2 Make autovacuum faster](#92-make-autovacuum-faster)
  - [9.3 Find what prevents the removal of dead rows](#93-find-what-prevents-the-removal-of-dead-rows)
  - [9.4 Decrease the size of a table without a stop](#94-decrease-the-size-of-a-table-without-a-stop)
  - [9.5 Prevent transaction ID wraparound](#95-prevent-transaction-id-wraparound)
- [10 Change the schema of a busy table](#10-change-the-schema-of-a-busy-table)
  - [10.1 Always set a lock limit](#101-always-set-a-lock-limit)
  - [10.2 Use the safe form of each change](#102-use-the-safe-form-of-each-change)
  - [10.3 Create an index on a busy table](#103-create-an-index-on-a-busy-table)
  - [10.4 Change a primary key from integer to bigint](#104-change-a-primary-key-from-integer-to-bigint)
  - [10.5 Remove old data with partitions](#105-remove-old-data-with-partitions)
- [11 Find and correct slow queries](#11-find-and-correct-slow-queries)
  - [11.1 Find the queries that use the most time](#111-find-the-queries-that-use-the-most-time)
  - [11.2 Read the plan](#112-read-the-plan)
  - [11.3 Correct the row estimates](#113-correct-the-row-estimates)
  - [11.4 Keep a good plan](#114-keep-a-good-plan)
- [12 Correct incidents](#12-correct-incidents)
  - [12.1 Sessions wait for a lock](#121-sessions-wait-for-a-lock)
  - [12.2 The WAL directory fills the disk](#122-the-wal-directory-fills-the-disk)
  - [12.3 No connections are available](#123-no-connections-are-available)
  - [12.4 A checksum error occurs](#124-a-checksum-error-occurs)
  - [12.5 The kernel stops a PostgreSQL process](#125-the-kernel-stops-a-postgresql-process)
- [13 Monitor the system](#13-monitor-the-system)
  - [13.1 Set alarms](#131-set-alarms)
  - [13.2 Collect the signals with one query](#132-collect-the-signals-with-one-query)
  - [13.3 Do the routine tasks](#133-do-the-routine-tasks)
  - [13.4 Install a minor release](#134-install-a-minor-release)
- [14 Terms and sources](#14-terms-and-sources)
  - [14.1 Technical terms](#141-technical-terms)
  - [14.2 Sources](#142-sources)

## 1 Use of this guide

This guide is for administrators and developers who know SQL, Linux and basic PostgreSQL operation. It does not explain basic SQL. Each section starts with a real problem and gives a procedure for it.

### 1.1 Example system

All procedures use the same example system. It is an online shop that receives approximately 3,000 transactions each second.

| Item | Value |
| --- | --- |
| Primary server | `pg-a`, 16 CPU cores, 64 GB of memory, NVMe disk |
| Standby server | `pg-b`, same hardware as `pg-a` |
| Backup server | `bak1`, with the directory `/backup` |
| Shared WAL archive | `/backup/wal`, mounted on `pg-a`, `pg-b` and `bak1` |
| Database | `shop`, 1.2 TB |
| Largest tables | `orders` (500 million rows), `order_items`, `audit_log` (one partition for each month) |
| Operating system | Debian or Ubuntu, with the packages from apt.postgresql.org |
| Data directory | `/var/lib/postgresql/19/main` |
| Configuration directory | `/etc/postgresql/19/main` |

On Red Hat systems, the data directory is usually `/var/lib/pgsql/19/data`. The configuration files are in the same directory, and the service name is `postgresql-19`.

### 1.2 Conventions

- Run shell commands as the operating system user `postgres`, unless the step starts with `sudo`.
- Run SQL commands in `psql` as a superuser, unless the step gives a different role.
- Replace host names, passwords, dates and limits with your values.
- **New in 19** identifies a function that older versions do not have.
- **CAUTION** identifies a risk of data loss or a stop of the service. Read the caution before you do the step.

### 1.3 Safety rules

1. Do each procedure on a test system first.
2. Make sure that you have a backup that you restored successfully. Refer to section 6.
3. Record each command and its result during a change.
4. Write the steps to go back before you start the change.

The authors tested most SQL commands and the main recovery steps on PostgreSQL 16. They did not run the commands that are available only in version 17 or later, and they had no version 19 server. Thus rule 1 is important.

## 2 Changes in PostgreSQL 19 that have an effect on operations

The two tables show the changes that are most important to an administrator. The [release notes](https://www.postgresql.org/docs/current/release-19.html) give the full list.

### 2.1 Changes that can break an upgrade or an application

| Change | Effect | Action |
| --- | --- | --- |
| RADIUS authentication is removed | RADIUS users cannot connect | Use a different method before the upgrade |
| `standard_conforming_strings` is always `on` | A dump that an old `pg_dump` made with the value `off` does not load | Make the dump with the version 19 `pg_dump` |
| `btree_gist` indexes on `inet` and `cidr` columns | `pg_upgrade` stops | Drop these indexes before the upgrade. Create them again after it |
| `max_locks_per_transaction` counts locks differently. The default is now 128 | An old value gives approximately half of the old capacity | Multiply your old value by 2 |
| `jit` is `off` by default | Large analytical queries can become slower | Set `jit = on` only for the reporting role, after a test |
| `io_workers` is removed | The server does not start if the parameter is in the file | Use `io_min_workers` and `io_max_workers` |
| Full text search and `pg_trgm` use the locale provider of the database. This has an effect only if the provider is not `libc` | Indexes can give incorrect results after `pg_upgrade` | Rebuild these indexes. Calculate stored `tsvector` values again |
| `MULE_INTERNAL` encoding is removed | `pg_upgrade` cannot move the database | Dump the database and restore it with `UTF8` |
| `sync_error_count` is now `sync_table_error_count` | Monitoring queries on `pg_stat_subscription_stats` fail | Change the queries |
| Wait event type `BUFFERPIN` is now `BUFFER` | Dashboards show no data for the old name | Change the dashboards |
| A successful MD5 login gives a warning | More messages for clients | Move all roles to SCRAM. Refer to section 5.3 |
| The parameter escape\_string\_warning is removed | The server does not start if the parameter is in the file | Remove the parameter |

### 2.2 New functions that make operations easier

| Function | Use | Section |
| --- | --- | --- |
| `REPACK (CONCURRENTLY)` | Decreases the size of a table while the application reads and writes it | 9.4 |
| Parallel autovacuum | Uses more than one process for the indexes of one table | 9.2 |
| `pg_stat_autovacuum_scores` | Shows which tables autovacuum will process first | 9.1 |
| `pg_plan_advice` and `pg_stash_advice` | Keep a good query plan without a change to the application | 11.4 |
| `WAIT FOR LSN` | Lets a session on a standby wait for its own data | 7.5 |
| Automatic logical WAL level | Starts logical replication without a restart | 8.1 |
| Sequence replication | Copies sequence values to the subscriber | 8.3 |
| `pg_stat_lock` and `pg_stat_recovery` | Show lock waits and the recovery status | 12.1, 7.2 |
| `EXPLAIN (ANALYZE, IO)` | Shows the asynchronous I/O of a query | 11.2 |
| `log_lock_waits` is `on` by default | Records each long lock wait in the log | 12.1 |

## 3 Upgrade a production cluster to PostgreSQL 19

**Problem:** The `shop` cluster operates on PostgreSQL 17. The business accepts a stop of 15 minutes.

### 3.1 Select the method

| Method | Stop of the service | Free disk space | How to go back |
| --- | --- | --- | --- |
| `pg_upgrade --clone` | Minutes | Small. Btrfs or XFS with reflink is necessary | Start the old cluster |
| `pg_upgrade --link` | Minutes | Small | Restore a backup, if the new cluster started |
| `pg_upgrade --swap` | Minutes. Usually the shortest when there are many relations | Small | Restore a backup, after `pg_upgrade` changed the old cluster |
| `pg_upgrade --copy` | Hours for 1 TB | Same as the size of the cluster | Start the old cluster |
| Logical replication | Usually less than 5 minutes | Same as the size of the database | Use the old server. Refer to section 8.2 |
| Dump and restore | Many hours for 1 TB | Same as the size of the database | Start the old cluster |

When you go back to the old cluster, you lose the data that applications wrote to the new cluster.

If the file system has reflink, use `--clone`. If not, use `--link` and keep the old standby as the way to go back.

### 3.2 Examine the old cluster

Do these steps at least two weeks before the upgrade.

1. In each database, find the `btree_gist` indexes that stop `pg_upgrade`:

   ```sql
   SELECT i.indrelid::regclass AS table_name,
          i.indexrelid::regclass AS index_name
   FROM pg_index AS i
   WHERE EXISTS (
       SELECT 1
       FROM pg_opclass AS o
       WHERE o.oid = ANY (i.indclass::oid[])
         AND o.opcname IN ('gist_inet_ops', 'gist_cidr_ops'));
   ```
2. In each database, find the indexes that you must rebuild after the upgrade:

   ```sql
   SELECT DISTINCT i.indexrelid::regclass AS index_name
   FROM pg_index AS i
   JOIN pg_opclass AS o ON o.oid = ANY (i.indclass::oid[])
   WHERE o.opcname IN ('tsvector_ops', 'gin_trgm_ops', 'gist_trgm_ops')
      OR pg_get_indexdef(i.indexrelid)
         ~* '(dmetaphone|metaphone|soundex|difference)';
   ```
3. Save the result of step 2. You will use it in section 3.5.
4. Find the authentication rules and the encodings that version 19 does not have:

   ```sql
   SELECT line_number, auth_method
   FROM pg_hba_file_rules
   WHERE auth_method = 'radius';
   
   SELECT datname
   FROM pg_database
   WHERE pg_encoding_to_char(encoding) = 'MULE_INTERNAL';
   ```
5. Find the parameters that are not at their default value:

   ```sql
   SELECT name, setting, unit, sourcefile
   FROM pg_settings
   WHERE source NOT IN ('default', 'override', 'client')
   ORDER BY name;
   ```
6. Remove the parameters that version 19 does not have from the new configuration.
7. Make sure that a version 19 package is available for each extension:

   ```sql
   SELECT extname, extversion FROM pg_extension ORDER BY extname;
   ```

### 3.3 Prepare the new cluster

1. Install the version 19 packages:

   ```bash
   sudo apt install postgresql-19
   ```
2. Remove the empty cluster that the package made:

   ```bash
   sudo pg_dropcluster --stop 19 main
   ```
3. Find the checksum setting of the old cluster:

   ```bash
   psql -p 5432 -Atc 'SHOW data_checksums'
   ```
4. If the result is `on`, make the new cluster with checksums:

   ```bash
   sudo pg_createcluster 19 main --port 5433 -- --data-checksums
   ```
5. If the result is `off`, make the new cluster without checksums:

   ```bash
   sudo pg_createcluster 19 main --port 5433 -- --no-data-checksums
   ```
6. Set `archive_mode = 'off'` until the upgrade is complete, because `--check` also starts the new cluster. Write this and the other production parameters in `/etc/postgresql/19/main/conf.d/10-production.conf`. Refer to section 4.
7. Copy the applicable rules from the old `pg_hba.conf` to the new file.
8. Do a check of the two clusters. The old cluster can continue to operate. If you selected a different method in section 3.1, replace `--clone` with its option:

   ```bash
   cd /var/lib/postgresql
   /usr/lib/postgresql/19/bin/pg_upgrade --check --clone \
     --old-bindir=/usr/lib/postgresql/17/bin \
     --new-bindir=/usr/lib/postgresql/19/bin \
     --old-datadir=/var/lib/postgresql/17/main \
     --new-datadir=/var/lib/postgresql/19/main \
     --old-options='-c config_file=/etc/postgresql/17/main/postgresql.conf' \
     --new-options='-c config_file=/etc/postgresql/19/main/postgresql.conf' \
     --old-port=5432 --new-port=5433
   ```
9. Correct the error in the report, then do step 8 again. `pg_upgrade` stops at the first error. Thus continue until it reports no error.

If the error is for the `btree_gist` indexes, `pg_upgrade` did not do the later checks. Do not drop these indexes in production now. Do section 3.3 on a restored copy of production, and drop the indexes there before step 8.

The checksum setting must be the same in the two clusters. The default for a new cluster is `on`.

### 3.4 Do the upgrade

Do the full procedure on a restored copy of production before the real date. Record the time of each step.

1. Make a full backup of the old cluster. Refer to section 6.
2. Stop the applications and the connection pooler.
3. Make sure that no application session stays connected:

   ```sql
   SELECT usename, application_name, count(*)
   FROM pg_stat_activity
   WHERE backend_type = 'client backend'
     AND pid <> pg_backend_pid()
   GROUP BY 1, 2;
   ```
4. Drop the indexes that you found in step 1 of section 3.2.
5. Stop the old primary while the old standby operates:

   ```bash
   sudo systemctl stop postgresql@17-main
   ```
6. On the old primary, read the last checkpoint:

   ```bash
   /usr/lib/postgresql/17/bin/pg_controldata /var/lib/postgresql/17/main \
     | grep 'Latest checkpoint location'
   ```
7. Stop the old standby. Do step 6 on it.
8. Make sure that the two results are the same. The old standby is now a full copy for recovery.
9. On the two servers, prevent the automatic start of the old cluster:

   ```bash
   echo manual | sudo tee /etc/postgresql/17/main/start.conf
   sudo systemctl daemon-reload
   ```

   > ⚠️ **CAUTION:** Do not start the old standby during the upgrade. If you use `--link` or `--swap`, it is your fastest way to go back.
10. Run the command from step 8 of section 3.3 again, without `--check`. Add `--jobs=8`.
11. Read the last lines of the output. They give the names of the scripts that you must run.
12. On `bak1`, move the WAL files of the old cluster to a different directory:

    ```bash
    mkdir /backup/wal-17
    find /backup/wal -maxdepth 1 -type f -exec mv -t /backup/wal-17 {} +
    ```
13. In the new configuration, set `port = 5432` and `archive_mode = 'on'`.
14. Start the new cluster:

    ```bash
    sudo systemctl start postgresql@19-main
    ```

After a return to the old version, the two clusters can write different WAL files with the same name. Thus step 12 is necessary.

### 3.5 Complete the upgrade

If the locale provider of a database is not `libc`, calculate its stored `tsvector` values again before step 6.

1. Run each SQL script that `pg_upgrade` made:

   ```bash
   psql -d postgres -f update_extensions.sql
   ```
2. Make statistics for the relations that have none:

   ```bash
   vacuumdb --all --analyze-in-stages --missing-stats-only --jobs=8
   ```
3. Rebuild the indexes from step 2 of section 3.2. If the provider is `libc`, rebuild only the indexes that use `soundex` and similar functions:

   ```sql
   REINDEX INDEX CONCURRENTLY public.products_search_idx;
   ```
4. Create the `inet` and `cidr` indexes again.
5. Do a test of the application with a small group of users.
6. Start all applications.
7. Update the activity counters, which autovacuum uses:

   ```bash
   vacuumdb --all --analyze-only --jobs=4
   ```
8. Make a full backup of the new cluster immediately. You cannot use old WAL files with the new cluster.
9. Make sure that `pg-b` has sufficient disk space for a second full copy. Then build the standby again. Refer to section 7.1.

   > ⚠️ **CAUTION:** Step 10 permanently removes the old cluster. You cannot go back after it.
10. After one week without problems, run `delete_old_cluster.sh`.

`pg_upgrade` copies most optimizer statistics. It does not copy physical replication slots. It copies logical slots only if the old version is 17 or later. The [pg\_upgrade page](https://www.postgresql.org/docs/current/pgupgrade.html) gives all options.

### 3.6 Go back to the old version

> ⚠️ **CAUTION:** You lose all data that applications wrote to version 19. Make this decision before you start all applications.

1. Stop the applications.
2. Stop the new cluster and prevent its automatic start:

   ```bash
   sudo systemctl stop postgresql@19-main
   echo manual | sudo tee /etc/postgresql/19/main/start.conf
   sudo systemctl daemon-reload
   ```
3. On `bak1`, put the old WAL files back:

   ```bash
   mkdir /backup/wal-19-failed
   find /backup/wal -maxdepth 1 -type f -exec mv -t /backup/wal-19-failed {} +
   find /backup/wal-17 -maxdepth 1 -type f -exec mv -t /backup/wal {} +
   ```
4. If you used `--clone` or `--copy`, start the old cluster on `pg-a`. Then start the old standby.
5. If you used `--link` or `--swap`, start the old standby on `pg-b` and promote it. Do not start the old cluster on `pg-a`.
6. Create again the indexes that you dropped in step 4 of section 3.4.
7. Write `auto` in the `start.conf` file of each version 17 cluster that you started.
8. Connect the applications to the version 17 primary and start them.
9. If you did step 5, make `pg-a` again as a standby of `pg-b`.

## 4 Configure a new production server

**Problem:** The new server `pg-a` has the default configuration. The default is for a small system and not for 64 GB of memory.

### 4.1 Write the configuration

Put your changes in one file. Do not change `postgresql.conf`. This makes the next upgrade and each comparison easier.

1. Write `/etc/postgresql/19/main/conf.d/10-production.conf`:

   ```ini
   # Connections
   listen_addresses = '*'
   max_connections = 200
   idle_in_transaction_session_timeout = '10min'
   
   # Memory: 64 GB server
   shared_buffers = '16GB'
   effective_cache_size = '48GB'
   work_mem = '32MB'
   maintenance_work_mem = '2GB'
   autovacuum_work_mem = '1GB'
   huge_pages = 'try'
   
   # Disk: NVMe
   random_page_cost = 1.1
   effective_io_concurrency = 32
   
   # WAL and checkpoints
   max_wal_size = '32GB'
   min_wal_size = '4GB'
   checkpoint_timeout = '15min'
   wal_compression = 'on'
   max_slot_wal_keep_size = '100GB'
   
   # Backup
   archive_mode = 'on'
   archive_command = '/usr/local/bin/archive_wal.sh "%p" "%f"'
   archive_timeout = '60s'
   restore_command = 'cp /backup/wal/%f "%p"'
   summarize_wal = 'on'
   
   # Parallel work
   max_worker_processes = 24
   max_parallel_workers = 8
   max_parallel_workers_per_gather = 2
   
   # Autovacuum
   autovacuum_max_workers = 5
   autovacuum_vacuum_cost_limit = 2000
   autovacuum_max_parallel_workers = 2
   
   # Log and statistics
   log_line_prefix = '%m [%p] %q%u@%d %a '
   log_min_duration_statement = '500ms'
   log_autovacuum_min_duration = '1min'
   log_statement = 'ddl'
   log_temp_files = '100MB'
   track_io_timing = 'on'
   shared_preload_libraries = 'pg_stat_statements'
   ```
2. Install the script `archive_wal.sh`. Refer to section 6.2.
3. Restart PostgreSQL:

   ```bash
   sudo systemctl restart postgresql@19-main
   ```
4. Make sure that the file has no errors:

   ```sql
   SELECT sourcefile, sourceline, name, error
   FROM pg_file_settings
   WHERE error IS NOT NULL;
   ```
5. Make sure that no parameter waits for a restart:

   ```sql
   SELECT name, setting FROM pg_settings WHERE pending_restart;
   ```

The first query must return no rows. If you do it before the restart, it also shows parameters that a reload cannot change.

### 4.2 Calculate the important values

| Parameter | How to calculate it | Effect of an incorrect value |
| --- | --- | --- |
| `shared_buffers` | Start with 25% of the memory. More than 40% is not usually better | A very large value takes memory from the operating system cache |
| `work_mem` | Free memory ÷ (active sessions × 3) | Too high: the kernel can stop PostgreSQL. Too low: sorts use the disk |
| `max_connections` | Number of server connections that the pooler opens, plus 20 | Too high: large snapshots and more memory |
| `max_wal_size` | WAL that the server writes in 15 minutes × 2 | Too low: too many checkpoints |
| `max_slot_wal_keep_size` | 50% of the free space on the WAL disk | No limit: a stopped standby can fill the disk |

**Example for `work_mem`:** The server has 64 GB. PostgreSQL and the operating system cache use 44 GB. The other 20 GB is for 200 sessions with 3 sort or hash operations each. The result is approximately 34 MB. Thus the file uses 32 MB.

Give more memory only to the role that uses it:

```sql
ALTER ROLE report_user SET work_mem = '256MB';
```

### 4.3 Use huge pages

Huge pages decrease the memory that Linux uses for page tables. This is important when `shared_buffers` is more than 8 GB.

1. Read the necessary number of pages:

   ```sql
   SHOW shared_memory_size_in_huge_pages;
   ```
2. Add 2% to the result. Set the kernel parameter, for example:

   ```bash
   echo 'vm.nr_hugepages = 8600' | sudo tee /etc/sysctl.d/30-postgresql.conf
   sudo sysctl --system
   ```
3. Restart PostgreSQL.
4. Make sure that the result of this command is `on`:

   ```sql
   SHOW huge_pages_status;
   ```
5. Set `huge_pages = 'on'`. The server then does not start without huge pages, and you see the problem immediately.

### 4.4 Know the I/O workers

PostgreSQL 19 starts and stops I/O workers automatically. The defaults are a minimum of 2 and a maximum of 8. If large scans are slow and the disk is not busy, increase `io_max_workers`:

```sql
ALTER SYSTEM SET io_max_workers = 16;
SELECT pg_reload_conf();
```

`ALTER SYSTEM` writes to `postgresql.auto.conf`, which has priority over all other files. Move the value to `10-production.conf` after the test, then run `ALTER SYSTEM RESET io_max_workers`.

## 5 Control access

**Problem:** All applications connect as the owner of the tables. One incorrect query from a report tool can remove a table.

### 5.1 Make roles for each task

The group roles hold the privileges. The login roles are members of the group roles.

| Role | Type | Privilege |
| --- | --- | --- |
| `shop_owner` | Group | Owns all objects |
| `shop_rw` | Group | Reads and writes data |
| `shop_ro` | Group | Reads data |
| `deploy` | Login | Changes the schema as `shop_owner` |
| `app_orders` | Login | Member of `shop_rw` |
| `report_user` | Login | Member of `shop_ro` |
| `monitor` | Login | Member of `pg_monitor` |

1. Create the roles:

   ```sql
   CREATE ROLE shop_owner NOLOGIN;
   CREATE ROLE shop_rw NOLOGIN;
   CREATE ROLE shop_ro NOLOGIN;
   
   CREATE ROLE deploy LOGIN IN ROLE shop_owner;
   CREATE ROLE app_orders LOGIN CONNECTION LIMIT 120 IN ROLE shop_rw;
   CREATE ROLE report_user LOGIN CONNECTION LIMIT 10 IN ROLE shop_ro;
   CREATE ROLE monitor LOGIN CONNECTION LIMIT 5 IN ROLE pg_monitor;
   ```
2. Connect to the database `shop`. Then give the privileges:

   ```sql
   ALTER DATABASE shop OWNER TO shop_owner;
   REVOKE ALL ON DATABASE shop FROM PUBLIC;
   GRANT CONNECT ON DATABASE shop TO shop_rw, shop_ro, monitor;
   GRANT TEMPORARY ON DATABASE shop TO shop_rw, shop_ro;
   
   ALTER SCHEMA public OWNER TO shop_owner;
   REVOKE CREATE ON SCHEMA public FROM PUBLIC;
   GRANT USAGE ON SCHEMA public TO shop_rw, shop_ro;
   
   GRANT SELECT, INSERT, UPDATE, DELETE
       ON ALL TABLES IN SCHEMA public TO shop_rw;
   GRANT USAGE, SELECT
       ON ALL SEQUENCES IN SCHEMA public TO shop_rw;
   GRANT SELECT ON ALL TABLES IN SCHEMA public TO shop_ro;
   ```
3. Give the same privileges on future objects:

   ```sql
   ALTER DEFAULT PRIVILEGES FOR ROLE shop_owner IN SCHEMA public
       GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO shop_rw;
   ALTER DEFAULT PRIVILEGES FOR ROLE shop_owner IN SCHEMA public
       GRANT USAGE, SELECT ON SEQUENCES TO shop_rw;
   ALTER DEFAULT PRIVILEGES FOR ROLE shop_owner IN SCHEMA public
       GRANT SELECT ON TABLES TO shop_ro;
   ```
4. Make sure that `deploy` always creates objects as `shop_owner`:

   ```sql
   ALTER ROLE deploy IN DATABASE shop SET role = 'shop_owner';
   ```
5. Set limits for the report role:

   ```sql
   ALTER ROLE report_user SET statement_timeout = '15min';
   ALTER ROLE report_user SET temp_file_limit = '50GB';
   ```

Then set a password for each login role with the `psql` command `\password`.

Step 3 has an effect only on objects that `shop_owner` creates. Thus step 4 is necessary.

If a different role owns the old tables, move them to `shop_owner`. Do this in each database that has the objects:

```sql
REASSIGN OWNED BY old_app_owner TO shop_owner;
```

If the old owner is `postgres`, this command fails. In that case, use `ALTER TABLE ... OWNER TO shop_owner` for each object.

### 5.2 Permit connections only from known networks

PostgreSQL reads `pg_hba.conf` from the top and uses the first rule that agrees with the connection.

1. Write the rules:

   ```text
   # TYPE     DATABASE     USER         ADDRESS        METHOD
   local      all          postgres                    peer
   hostssl    shop         app_orders   10.20.1.0/24   scram-sha-256
   hostssl    shop         report_user  10.20.5.0/24   scram-sha-256
   hostssl    shop         deploy       10.20.9.10/32  scram-sha-256
   hostssl    all          monitor      10.20.9.20/32  scram-sha-256
   hostssl    replication  replicator   10.20.0.0/28   scram-sha-256
   hostssl    replication  backup_user  10.20.0.0/28   scram-sha-256
   hostssl    postgres     replicator   10.20.0.0/28   scram-sha-256
   host       all          all          0.0.0.0/0      reject
   host       all          all          ::/0           reject
   ```
2. Make sure that the file has no errors:

   ```sql
   SELECT line_number, error FROM pg_hba_file_rules WHERE error IS NOT NULL;
   ```
3. Load the file:

   ```sql
   SELECT pg_reload_conf();
   ```
4. Do a connection test from each network before you close your session.

### 5.3 Move from MD5 to SCRAM

PostgreSQL 19 gives a warning after each successful MD5 login. A future version will remove MD5.

1. Find the roles that have an MD5 password:

   ```sql
   SELECT rolname FROM pg_authid WHERE rolpassword LIKE 'md5%' ORDER BY 1;
   ```
2. Make sure that the result of `SHOW password_encryption` is `scram-sha-256`.
3. Make sure that each client driver can use SCRAM.
4. Set the password again for each role. The `psql` command `\password` does not write the password to the log:

   ```text
   \password app_orders
   ```
5. Do step 1 again. Continue only when the result has no rows.
6. Replace `md5` with `scram-sha-256` in `pg_hba.conf`. Then load the file.

In `pg_hba.conf`, the method `md5` also accepts SCRAM passwords. Thus you can change the roles one at a time without a stop.

### 5.4 Encrypt connections

1. Get a server certificate that contains the names `pg-a.shop.example` and `pg-b.shop.example`. If not, clients reject `pg-b` after a failover.
2. Make sure that the key file has the mode `0600` and the owner `postgres`.
3. Add these lines to `10-production.conf`:

   ```ini
   ssl = 'on'
   ssl_cert_file = '/etc/postgresql/tls/server.crt'
   ssl_key_file = '/etc/postgresql/tls/server.key'
   ssl_min_protocol_version = 'TLSv1.2'
   ```
4. Load the configuration. A restart is not necessary.
5. Set `sslmode=verify-full` and `sslrootcert` in each client. A lower mode does not make sure that the server is the correct one.
6. Find sessions that do not use TLS:

   ```sql
   SELECT a.usename, a.client_addr, a.application_name
   FROM pg_stat_activity AS a
   JOIN pg_stat_ssl AS s USING (pid)
   WHERE a.client_addr IS NOT NULL AND NOT s.ssl;
   ```

## 6 Back up the cluster and recover data

**Problem:** At 14:32 a developer removes the table `order_items` from production. The standby removes it also, less than one second later. A standby is not a backup.

### 6.1 Select the backup methods

| Method | Recovers to | Use |
| --- | --- | --- |
| Physical backup + WAL archive | A time that you select | Primary method for production |
| Incremental physical backup | Same, with less disk space and time | Daily backup of a large cluster |
| `pg_dump` | The start time of the dump | One table, one database, or a move to a different version |

This section uses only the tools that PostgreSQL supplies. For many clusters, use a tool such as pgBackRest or Barman. Such a tool also does retention, encryption and parallel copy.

### 6.2 Archive the WAL files

Before you start, install the package `postgresql-19` on `bak1`. Let the user `postgres` on `bak1` connect to `pg-a` and `pg-b` with an SSH key. Create the directories `wal`, `full`, `incr`, `conf`, `tmp` and `archive` in `/backup` on `bak1`. Make `postgres` the owner of `/backup` and of these directories. Set the mode `0700`.

1. Write the script `/usr/local/bin/archive_wal.sh` on `pg-a` and `pg-b`:

   ```bash
   #!/bin/sh
   # Usage: archive_wal.sh <path> <file name>
   set -eu
   src="$1"
   dst="/backup/wal/$2"
   if [ -f "$dst" ]; then
       # The file is already there. This is correct only if it is identical.
       exec cmp -s "$src" "$dst"
   fi
   tmp="$dst.tmp.$$"
   cp "$src" "$tmp"
   sync "$tmp"
   mv "$tmp" "$dst"
   sync /backup/wal
   ```
2. Make the script executable:

   ```bash
   sudo chmod 755 /usr/local/bin/archive_wal.sh
   ```
3. Set the parameters from section 4.1. `archive_mode` has an effect only after a restart.
4. Send one WAL file to the archive:

   ```sql
   SELECT pg_switch_wal();
   ```
5. Make sure that `last_archived_time` is new and that `failed_count` does not increase:

   ```sql
   SELECT last_archived_wal, last_archived_time,
          failed_count, last_failed_wal, last_failed_time
   FROM pg_stat_archiver;
   ```

The script never replaces a different file. This prevents damage to the archive when two servers use the same directory by mistake.

### 6.3 Make full and incremental backups

1. Create the backup role on `pg-a`:

   ```sql
   CREATE ROLE backup_user LOGIN REPLICATION;
   ```
2. Set its password with `\password backup_user`. On `bak1`, write this password in `~/.pgpass`, in one line for `pg-a` and one line for `pg-b`. Use the format from step 3 of section 7.1. Give the file the mode `0600`.
3. Each Sunday, make a full backup on `bak1`:

   ```bash
   pg_basebackup -h pg-a -U backup_user -D /backup/full/2026-12-20 \
     --checkpoint=fast --wal-method=stream --progress
   ```
4. On each other day, make an incremental backup that uses the full backup:

   ```bash
   pg_basebackup -h pg-a -U backup_user -D /backup/incr/2026-12-22 \
     --incremental=/backup/full/2026-12-20/backup_manifest \
     --checkpoint=fast --wal-method=stream --progress
   ```
5. Do a check of each backup:

   ```bash
   /usr/lib/postgresql/19/bin/pg_verifybackup /backup/incr/2026-12-22
   ```
6. Save the configuration files and the roles:

   ```bash
   ssh pg-a 'tar -C /etc -czf - postgresql' > /backup/conf/2026-12-22.tar.gz
   ssh pg-a 'pg_dumpall --globals-only' > /backup/conf/globals-2026-12-22.sql
   ```

On Debian, the configuration files are not in the data directory. Thus `pg_basebackup` does not copy them, and step 6 is necessary. The file with the roles contains password hashes. Give it the mode `0600`.

`summarize_wal` must be `on` before the full backup starts. The server keeps the WAL summaries for 10 days by default. Thus the full backup must not be older than 10 days when you make an incremental backup from it.

### 6.4 Recover a dropped table

This procedure restores a copy of the cluster on `bak1` to the time immediately before 14:32. Production continues to operate.

1. Record the time of the mistake. If `log_statement` is `ddl`, find it in the log of `pg-a`:

   ```bash
   grep -i 'drop table' /var/log/postgresql/postgresql-19-main.log
   ```
2. On `pg-a`, send the current WAL file to the archive with `SELECT pg_switch_wal()`.

   > ⚠️ **CAUTION:** Make sure that you are on `bak1` and that the path in step 3 ends with `/restore`. The command permanently removes the directory.
3. On `bak1`, make an empty cluster and remove its data files:

   ```bash
   sudo pg_createcluster 19 restore --port 5440
   rm -rf /var/lib/postgresql/19/restore
   ```
4. Select the newest backup that was complete before the target time. Make one full data directory from it and its full backup:

   ```bash
   /usr/lib/postgresql/19/bin/pg_combinebackup \
     /backup/full/2026-12-20 /backup/incr/2026-12-22 \
     --output=/var/lib/postgresql/19/restore
   ```

   > ⚠️ **CAUTION:** Keep `archive_mode` at `off` on the restored cluster. If not, it can write its WAL files to the production archive.
5. Write `/etc/postgresql/19/restore/conf.d/recovery.conf`:

   ```ini
   restore_command = 'cp /backup/wal/%f "%p"'
   recovery_target_time = '2026-12-22 14:31:50+00'
   recovery_target_action = 'pause'
   archive_mode = 'off'
   hot_standby = 'on'
   max_connections = 200
   max_worker_processes = 24
   shared_buffers = '4GB'
   ```
6. Tell PostgreSQL to do a recovery, then start the cluster:

   ```bash
   touch /var/lib/postgresql/19/restore/recovery.signal
   sudo pg_ctlcluster 19 restore start
   ```
7. Connect with `psql -p 5440 -d shop`. Monitor the recovery until the second value is `paused`:

   ```sql
   SELECT pg_last_xact_replay_timestamp(), pg_get_wal_replay_pause_state();
   ```
8. Make sure that the table is there and that its newest rows are correct:

   ```sql
   SELECT count(*), max(created_at) FROM order_items;
   ```
9. If the query in step 8 waits, the recovery holds a lock from the `DROP TABLE`. In a second session, run `SELECT pg_wal_replay_resume()`. This stops the recovery at the target and releases the lock.
10. If the target time is not correct, do step 14. Then start again from step 3 with a different time.
11. Make sure that `order_items` does not exist in production. Then copy the table to production:

    ```bash
    pg_dump -p 5440 -d shop --table=public.order_items --format=custom \
      --file=/backup/tmp/order_items.dump
    ssh pg-a 'pg_restore -d shop' < /backup/tmp/order_items.dump
    ```
12. In production, create again the foreign keys and views that `DROP TABLE ... CASCADE` removed.
13. Run `ANALYZE order_items`.
14. Remove the restored cluster:

    ```bash
    sudo pg_dropcluster --stop 19 restore
    ```

After step 11, read all errors and examine the privileges with `\dp order_items`. A foreign key can fail because production removed an order after 14:32. The rows are there, but the constraint is not. Remove the rows without an order, then add the constraint again.

Use the same procedure after a `DELETE` or `UPDATE` with an incorrect condition. In that case, replace step 11 with the commands that follow. Then compare the two tables and copy only the necessary rows:

```bash
ssh pg-a "psql -d shop -c 'CREATE TABLE order_items_restored (LIKE order_items)'"
psql -p 5440 -d shop -c 'COPY order_items TO STDOUT' \
  | ssh pg-a "psql -d shop -c 'COPY order_items_restored FROM STDIN'"
```

### 6.5 Do a restore test each month

A backup that you did not restore is not reliable. Each month, do steps 3 to 8 and step 14 of section 6.4 with the newest backup. Set `recovery_target_time` to 10 minutes after the end of this backup. Make sure that the archive contains newer WAL. Record the two results that follow:

- The time from the start to a cluster that you can use. This is your real recovery time.
- The age of the newest file in the WAL archive. This is the data that you can lose.

### 6.6 Remove old backups

Keep a minimum of two full backups and all WAL files from the start of the oldest one.

1. Read the name of the first necessary WAL file:

   ```bash
   grep 'START WAL LOCATION' /backup/full/2026-12-13/backup_label
   ```

   The name is in the parentheses, for example `(file 000000010000032A00000045)`.
2. Show the files that the command will remove. This does not remove them:

   ```bash
   /usr/lib/postgresql/19/bin/pg_archivecleanup -n \
     /backup/wal 000000010000032A00000045
   ```

   > ⚠️ **CAUTION:** Make sure that the list is correct before you do step 3. You cannot recover without the necessary WAL files.
3. Run the command again without `-n`.
4. Remove the full and incremental backups that are older than that date.

### 6.7 Restore production on a new server

**Problem:** A fire stops `pg-a` and `pg-b`. Only `bak1` is available. You lose the data that was not yet in the archive, which is usually one or two minutes.

1. On the new server, install the packages. Restore the configuration files and the TLS files from `/backup/conf`. Let the user `postgres` on `bak1` connect to the new server with an SSH key.
2. Mount `/backup/wal` on the new server and install `archive_wal.sh` from section 6.2. If `huge_pages` is `on`, also do step 2 of section 4.3.

   > ⚠️ **CAUTION:** Make sure that you are on the new server. Step 3 permanently removes the data directory.
3. Stop the new cluster and remove its empty data directory:

   ```bash
   sudo systemctl stop postgresql@19-main
   rm -rf /var/lib/postgresql/19/main
   ```
4. On `bak1`, combine the newest backups and copy them to the new server:

   ```bash
   /usr/lib/postgresql/19/bin/pg_combinebackup \
     /backup/full/2026-12-20 /backup/incr/2026-12-22 --output=/backup/tmp/main
   rsync -a /backup/tmp/main/ pg-new:/var/lib/postgresql/19/main/
   ```
5. On the new server, make sure that `restore_command` is in `10-production.conf`. Do not set a recovery target.
6. Start the recovery. PostgreSQL reads all available WAL files and then becomes a primary:

   ```bash
   touch /var/lib/postgresql/19/main/recovery.signal
   sudo systemctl start postgresql@19-main
   ```
7. Do `SELECT pg_is_in_recovery()` until the result is `f`.
8. Connect the applications to the new server.
9. Make a new full backup. Then make a new standby with section 7.1.

## 7 Operate a standby and do a failover

**Problem:** The disk controller of `pg-a` fails at 02:00. The person on call must move the service to `pg-b` without data damage.

### 7.1 Make a standby

1. On `pg-a`, create the replication role. Then set its password with `\password replicator`:

   ```sql
   CREATE ROLE replicator LOGIN REPLICATION;
   ```
2. On `pg-b`, install the packages.
3. On `pg-a` and `pg-b`, write the password in `/var/lib/postgresql/.pgpass`. Give the file the mode `0600`:

   ```text
   pg-a:5432:*:replicator:<password>
   pg-b:5432:*:replicator:<password>
   ```
4. Copy `10-production.conf`, `pg_hba.conf`, `archive_wal.sh` and the TLS files from `pg-a` to `pg-b`. If `huge_pages` is `on`, also do step 2 of section 4.3 on `pg-b`.

   > ⚠️ **CAUTION:** Make sure that you are on `pg-b`. On `pg-a`, step 5 removes the production data.
5. Stop the cluster on `pg-b` and remove its empty data directory:

   ```bash
   sudo systemctl stop postgresql@19-main
   rm -rf /var/lib/postgresql/19/main
   ```
6. Copy the data and create the replication slot `pg_b`. If the slot is already there, do not use `--create-slot`:

   ```bash
   pg_basebackup \
     -d 'host=pg-a user=replicator dbname=postgres application_name=pg_b' \
     -D /var/lib/postgresql/19/main \
     --create-slot --slot=pg_b --write-recovery-conf \
     --wal-method=stream --checkpoint=fast --progress
   ```
7. Start the standby:

   ```bash
   sudo systemctl start postgresql@19-main
   ```
8. On `pg-a`, make sure that `state` is `streaming`:

   ```sql
   SELECT application_name, state, sync_state,
          pg_size_pretty(pg_wal_lsn_diff(
              pg_current_wal_lsn(), replay_lsn)) AS replay_delay
   FROM pg_stat_replication;
   ```

Some parameters on the standby must not be lower than on the primary. These are `max_connections`, `max_worker_processes`, `max_wal_senders`, `max_prepared_transactions` and `max_locks_per_transaction`. When you increase one of them, change the standby first.

### 7.2 Monitor the standby

Run this query on the standby. `pg_stat_recovery` is new in 19:

```sql
SELECT r.last_replayed_end_lsn,
       r.recovery_last_xact_time,
       now() - r.recovery_last_xact_time AS time_delay,
       r.pause_state,
       w.status AS receiver_status
FROM pg_stat_recovery AS r
LEFT JOIN pg_stat_wal_receiver AS w ON true;
```

If the primary writes no data, `time_delay` increases but there is no problem. Thus always compare it with `replay_delay` from section 7.1.

### 7.3 Do an emergency failover

Asynchronous replication can lose the last transactions. The quantity is usually less than one second of data.

1. Make sure that `pg-a` is not available from a minimum of two different networks.

   > ⚠️ **CAUTION:** Do not promote `pg-b` while `pg-a` can accept writes. Two primaries cause different data on each server, and you cannot merge it automatically.
2. Stop `pg-a` fully. Remove its power or its network connection.
3. On `pg-b`, record the last position that it received:

   ```sql
   SELECT pg_last_wal_receive_lsn(), pg_last_wal_replay_lsn(),
          pg_last_xact_replay_timestamp();
   ```
4. Promote `pg-b`:

   ```sql
   SELECT pg_promote(wait => true, wait_seconds => 60);
   ```
5. Make sure that the result of this query is `f`:

   ```sql
   SELECT pg_is_in_recovery();
   ```
6. Send the clients to `pg-b`. If the connection string has the two hosts, the driver finds the primary automatically:

   ```text
   postgresql://app_orders@pg-a.shop.example,pg-b.shop.example/shop?target_session_attrs=read-write&sslmode=verify-full
   ```
7. Make sure that `pg-b` archives its WAL files. Refer to step 5 of section 6.2.
8. Make a new full backup of `pg-b`. In all backup commands and scheduled jobs, replace `pg-a` with `pg-b`.
9. Before the power of `pg-a` returns, read section 7.4. PostgreSQL on `pg-a` can start automatically as a second primary.

For an automatic failover, use a cluster manager such as Patroni. PostgreSQL does not find a failed primary automatically.

### 7.4 Use the old primary as the new standby

`pg_rewind` copies only the blocks that are different. It is much faster than a full copy of 1.2 TB. It operates only with data checksums or `wal_log_hints = on`.

1. On `pg-b`, create a slot for `pg-a`:

   ```sql
   SELECT pg_create_physical_replication_slot('pg_a', true);
   ```
2. On `pg-b`, let the role `replicator` read the necessary files:

   ```sql
   GRANT EXECUTE ON FUNCTION pg_ls_dir(text, boolean, boolean) TO replicator;
   GRANT EXECUTE ON FUNCTION pg_stat_file(text, boolean) TO replicator;
   GRANT EXECUTE ON FUNCTION pg_read_binary_file(text) TO replicator;
   GRANT EXECUTE ON FUNCTION
       pg_read_binary_file(text, bigint, bigint, boolean) TO replicator;
   ```

   > ⚠️ **CAUTION:** After an emergency failover, keep `pg-a` disconnected from all networks until step 4 is complete. If not, clients can write to the old primary.
3. Start the machine `pg-a` and use its console.
4. Prevent the automatic start of PostgreSQL, then stop it:

   ```bash
   echo manual | sudo tee /etc/postgresql/19/main/start.conf
   sudo systemctl daemon-reload
   sudo systemctl stop postgresql@19-main
   ```
5. Connect `pg-a` to the network again.
6. Do a test of the operation:

   ```bash
   /usr/lib/postgresql/19/bin/pg_rewind --dry-run --progress \
     --target-pgdata=/var/lib/postgresql/19/main \
     --config-file=/etc/postgresql/19/main/postgresql.conf \
     --restore-target-wal --write-recovery-conf \
     --source-server='host=pg-b user=replicator dbname=postgres application_name=pg_a'
   ```
7. Run the command again without `--dry-run`.
8. Make sure that the file `standby.signal` is in the data directory of `pg-a`.
9. Add the correct slot name to the end of `postgresql.auto.conf` on `pg-a`. This file can contain the old name from `pg-b`:

   ```bash
   echo "primary_slot_name = 'pg_a'" \
     >> /var/lib/postgresql/19/main/postgresql.auto.conf
   ```
10. Write `auto` in `start.conf` again. Then start PostgreSQL:

    ```bash
    echo auto | sudo tee /etc/postgresql/19/main/start.conf
    sudo systemctl daemon-reload
    sudo systemctl start postgresql@19-main
    ```
11. On `pg-b`, do step 8 of section 7.1.
12. On `pg-a`, remove the old slots. If they stay, they keep WAL and can stop the slot synchronization of section 8.5:

    ```sql
    SELECT pg_drop_replication_slot(slot_name)
    FROM pg_replication_slots
    WHERE NOT active
      AND (slot_name = 'pg_b' OR (failover AND NOT synced));
    ```

If `pg-a` did not stop correctly, step 6 fails with `target server must be shut down cleanly`. This is normal after a failure. Continue with step 7, which repairs this condition automatically.

If step 7 fails, make a full copy from `pg-b`:

> ⚠️ **CAUTION:** Make sure that you are on `pg-a`. On `pg-b`, the first command removes the production data.

```bash
rm -rf /var/lib/postgresql/19/main
pg_basebackup \
  -d 'host=pg-b user=replicator dbname=postgres application_name=pg_a' \
  -D /var/lib/postgresql/19/main \
  --slot=pg_a --write-recovery-conf \
  --wal-method=stream --checkpoint=fast --progress
```

Then continue with step 10.

### 7.5 Read your own data from a standby

**Problem:** A customer pays an order. The next page reads from the standby and shows the order as not paid.

PostgreSQL 19 has the command `WAIT FOR LSN` for this problem.

1. After the `COMMIT` on the primary, the application reads the WAL position:

   ```sql
   SELECT pg_current_wal_insert_lsn();
   ```
2. The application keeps the value in the user session.
3. Before the read, the application waits on the standby for a maximum of 500 ms:

   ```sql
   WAIT FOR LSN '32A/45F01B78' WITH (TIMEOUT '500ms', NO_THROW);
   ```
4. If the status is `success`, the application reads from the standby.
5. If the status is `timeout` or `not in recovery`, the application reads from the primary.

Send `WAIT FOR` outside a transaction block, or as the first command in it. You cannot use it in a function.

### 7.6 Do a planned switchover

1. Make sure that `replay_delay` is less than 16 MB.
2. Stop the applications or pause the pooler.
3. Stop `pg-a` in the normal mode. It sends all its WAL to the standby before it stops:

   ```bash
   sudo systemctl stop postgresql@19-main
   ```
4. On `pg-a`, read `Latest checkpoint location` with `pg_controldata`.
5. On `pg-b`, make sure that `pg_last_wal_replay_lsn()` is higher than this value.
6. Do steps 4 to 7 of section 7.3.
7. Start the applications or the pooler.
8. Do step 8 of section 7.3. The applications can operate during the backup.
9. Do section 7.4. After a normal stop, `pg_rewind` usually reports that no rewind is necessary. Do all the other steps of section 7.4.

A standby that does not reply can hold the shutdown of the primary. In version 19, `wal_sender_shutdown_timeout` sets a limit for this time. The default has no limit.

### 7.7 Prevent the loss of committed transactions

With synchronous replication, `COMMIT` waits for a standby. Use a minimum of two standbys:

```ini
synchronous_standby_names = 'ANY 1 (pg_b, pg_c)'
```

If you have only one synchronous standby and it stops, all commits on the primary wait.

## 8 Move a database with logical replication

**Problem:** The business accepts only a 5-minute stop for the move from PostgreSQL 16 on `pg-old` to PostgreSQL 19 on `pg-a`.

### 8.1 Know the limits

- Logical replication copies rows. It does not copy schema changes, large objects, roles or the data of materialized views.
- Each published table that receives `UPDATE` or `DELETE` must have a primary key or a different replica identity.
- Sequence replication works only if the publisher has version 19 or later.
- On version 19, `wal_level = replica` is sufficient. The server changes the effective level to `logical` when the first logical slot is created.
- On older versions, you must set `wal_level = logical` and restart the publisher.

To see the effective level on version 19, run `SHOW effective_wal_level`.

### 8.2 Move from an older version to 19

1. On `pg-old`, find the tables that have no primary key:

   ```sql
   SELECT c.oid::regclass AS table_name
   FROM pg_class AS c
   JOIN pg_namespace AS n ON n.oid = c.relnamespace
   WHERE c.relkind IN ('r', 'p')
     AND c.relpersistence = 'p'
     AND n.nspname NOT IN ('pg_catalog', 'information_schema')
     AND NOT EXISTS (
         SELECT 1 FROM pg_index AS i
         WHERE i.indrelid = c.oid AND i.indisprimary)
   ORDER BY 1;
   ```

   > ⚠️ **CAUTION:** Do step 2 before you create the publication. If you publish a table without an identity, each `UPDATE` and `DELETE` on it fails in production.
2. Add a primary key to each table in the list. If this is not possible, use the full row as the identity:

   ```sql
   ALTER TABLE public.legacy_import REPLICA IDENTITY FULL;
   ```
3. On `pg-old`, set `wal_level = logical` and `max_slot_wal_keep_size`. Then restart PostgreSQL during a quiet period.
4. On `pg-old`, in the database `shop`, create the replication role:

   ```sql
   CREATE ROLE repl_shop LOGIN REPLICATION;
   GRANT CONNECT ON DATABASE shop TO repl_shop;
   GRANT USAGE ON SCHEMA public TO repl_shop;
   GRANT SELECT ON ALL TABLES IN SCHEMA public TO repl_shop;
   ```
5. On `pg-old`, set a password for `postgres` and `repl_shop` with `\password`.
6. In `pg_hba.conf` on `pg-old`, add this rule above the other `host` rules. Then load the file:

   ```text
   hostssl    all    postgres,repl_shop    10.20.0.1/32    scram-sha-256
   ```
7. On `pg-a`, write the two passwords in `/var/lib/postgresql/.pgpass`.
8. Stop all schema changes until the move is complete.
9. On `pg-a`, copy the roles and the schema with the version 19 tools:

   ```bash
   pg_dumpall -h pg-old --roles-only | psql -d postgres
   pg_dump -h pg-old -d shop --create --schema-only \
     | psql -d postgres -v ON_ERROR_STOP=1
   ```

   The first command shows an error for the role `postgres`, because the role is already there. Ignore it.
10. On `pg-old`, in the database `shop`, create the publication:

    ```sql
    CREATE PUBLICATION pub_move FOR ALL TABLES;
    ```
11. On `pg-a`, in the database `shop`, create the subscription. This starts the copy:

    ```sql
    CREATE SUBSCRIPTION sub_move
        CONNECTION 'host=pg-old dbname=shop user=repl_shop'
        PUBLICATION pub_move;
    ```
12. On `pg-a`, monitor the copy until this query returns no rows:

    ```sql
    SELECT srrelid::regclass, srsubstate
    FROM pg_subscription_rel
    WHERE srsubstate <> 'r';
    ```
13. On `pg-old`, monitor the delay and the WAL that the slot keeps:

    ```sql
    SELECT slot_name, active, wal_status, confirmed_flush_lsn,
           pg_size_pretty(pg_wal_lsn_diff(
               pg_current_wal_lsn(), confirmed_flush_lsn)) AS delay
    FROM pg_replication_slots
    WHERE slot_type = 'logical';
    ```
14. On `pg-a`, run `vacuumdb -d shop --analyze-only --jobs=8`.

The first copy of a large table can continue for hours. During this time `pg-old` keeps all new WAL. Make sure that its disk has sufficient space.

### 8.3 Do the cutover

1. Stop the applications.
2. On `pg-old`, prevent new writes, then close the old sessions:

   ```sql
   ALTER DATABASE shop SET default_transaction_read_only = on;
   
   SELECT pg_terminate_backend(pid)
   FROM pg_stat_activity
   WHERE datname = 'shop'
     AND backend_type = 'client backend'
     AND pid <> pg_backend_pid();
   ```
3. On `pg-old`, read the position:

   ```sql
   SELECT pg_current_wal_lsn();
   ```
4. Do step 13 of section 8.2 again until `confirmed_flush_lsn` is not less than this position.
5. On `pg-a`, read the sequence values from `pg-old` and write a script:

   ```bash
   psql -h pg-old -d shop -At -o /tmp/set_sequences.sql <<'SQL'
   SELECT format('SELECT setval(%L, %s, %L);',
                 format('%I.%I', schemaname, sequencename),
                 coalesce(last_value, start_value),
                 last_value IS NOT NULL)
   FROM pg_sequences;
   SQL
   ```
6. Run the script on `pg-a`:

   ```bash
   psql -d shop -v ON_ERROR_STOP=1 -f /tmp/set_sequences.sql
   ```
7. On `pg-a`, run `REFRESH MATERIALIZED VIEW` for each materialized view. Then compare the number of rows and the newest row of the important tables on the two servers.
8. On `pg-a`, remove the subscription. This also removes the slot on `pg-old`:

   ```sql
   DROP SUBSCRIPTION sub_move;
   ```
9. Connect the applications to `pg-a` and start them.
10. Keep `pg-old` in the read-only mode for one week. Then remove it.

To go back before step 9, stop the applications and connect to the database `postgres` on `pg-old`. Then run `ALTER DATABASE shop RESET default_transaction_read_only`. After step 9, the old server does not have the new data.

`default_transaction_read_only` does not stop a session that changes the parameter. Thus step 1 is always necessary.

**If the publisher has version 19:** Publish the sequences also. Then replace steps 5 and 6 with one command on the subscriber:

```sql
-- On the publisher
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO repl_shop;
CREATE PUBLICATION pub_move FOR ALL TABLES, ALL SEQUENCES;

-- On the subscriber, after the applications stop
ALTER SUBSCRIPTION sub_move REFRESH SEQUENCES;
```

The last command is necessary, because the server does not copy the sequence values continuously. It starts a background copy. Do step 12 of section 8.2 again until it returns no rows. Then compare the sequence values on the two servers before you remove the subscription.

### 8.4 Publish only some tables

The report server must have all tables, but not the tables with personal data. Version 19 can exclude tables:

```sql
CREATE PUBLICATION pub_reports
    FOR ALL TABLES EXCEPT (TABLE customer_secrets, sessions);
```

A new table becomes part of the publication automatically. Examine this list each time you add a table with personal data.

### 8.5 Keep logical replication after a failover

A logical slot stays on the primary unless you synchronize it to the standby. Do these steps if a subscriber must continue after section 7.3.

1. On the subscriber, enable the failover property of the slot:

   ```sql
   ALTER SUBSCRIPTION sub_reports DISABLE;
   ALTER SUBSCRIPTION sub_reports SET (failover = true);
   ALTER SUBSCRIPTION sub_reports ENABLE;
   ```
2. On the standby, set these parameters. `primary_conninfo` must contain a `dbname`:

   ```ini
   sync_replication_slots = 'on'
   hot_standby_feedback = 'on'
   primary_slot_name = 'pg_b'
   ```
3. On the primary, make the logical senders wait for the standby:

   ```ini
   synchronized_standby_slots = 'pg_b'
   ```
4. In `pg_hba.conf` on the primary, let `replicator` connect to the database in `dbname`. On the two servers, also add a `hostssl` rule that lets `repl_shop` connect to `shop`. Put it above the `reject` rules. Then load the configuration on the two servers with `SELECT pg_reload_conf()`.
5. On the standby, make sure that `synced` is `t` and `temporary` is `f`:

   ```sql
   SELECT slot_name, synced, temporary, slotsync_skip_reason
   FROM pg_replication_slots
   WHERE slot_type = 'logical';
   ```

During a failover, do these steps also:

1. Before you promote `pg-b`, run `ALTER SUBSCRIPTION sub_reports DISABLE` on the subscriber.
2. After the promotion, connect the subscriber to `pg-b`:

   ```sql
   ALTER SUBSCRIPTION sub_reports
       CONNECTION 'host=pg-b dbname=shop user=repl_shop';
   ALTER SUBSCRIPTION sub_reports ENABLE;
   ```
3. On `pg-b`, remove `pg_b` from `synchronized_standby_slots`. If not, the subscriber waits for a slot that is not there.

After section 7.4, do steps 2 to 5 of the first procedure again with `pg-a` as the standby. Use the slot name `pg_a`.

In step 1 of the first procedure, run the commands one at a time. If the second command reports that the slot is active, wait some seconds. Then run it again before you run the third command.

If `pg-b` stops, the subscribers in step 3 also wait. Remove its name from the parameter if the repair continues for a long time.

## 9 Control vacuum, bloat and wraparound

**Problem:** The table `orders` has 90 million dead rows. The disk use increases each day and the queries become slower.

### 9.1 Find the tables that autovacuum must process

Version 19 gives each table a score. Autovacuum processes the table with the highest score first.

```sql
SELECT s.schemaname, s.relname,
       round(s.score::numeric, 2) AS score,
       s.do_vacuum, s.do_analyze, s.for_wraparound,
       t.n_dead_tup, t.last_autovacuum
FROM pg_stat_autovacuum_scores AS s
JOIN pg_stat_all_tables AS t USING (relid)
ORDER BY s.score DESC
LIMIT 20;
```

With the default weights, a score of more than 1 shows that the table is ready for a vacuum or an analyze. If many tables have a high score for hours, autovacuum is too slow.

### 9.2 Make autovacuum faster

1. See what the workers do now:

   ```sql
   SELECT p.pid, p.relid::regclass, p.phase, p.started_by, p.mode,
          p.heap_blks_scanned, p.heap_blks_total, p.index_vacuum_count
   FROM pg_stat_progress_vacuum AS p;
   ```
2. For a very large table, start the vacuum when 1% of the rows are dead. The default is 20%:

   ```sql
   ALTER TABLE orders SET (
       autovacuum_vacuum_scale_factor = 0.01,
       autovacuum_vacuum_threshold = 10000,
       autovacuum_analyze_scale_factor = 0.005);
   ```
3. If the disk is not busy, increase the cost limit:

   ```sql
   ALTER SYSTEM SET autovacuum_vacuum_cost_limit = 4000;
   SELECT pg_reload_conf();
   ```
4. If a table has many large indexes, use parallel workers. This is new in 19 and `0` is the default:

   ```sql
   ALTER SYSTEM SET autovacuum_max_parallel_workers = 4;
   SELECT pg_reload_conf();
   ```
5. If `index_vacuum_count` is more than 1, increase `autovacuum_work_mem`.
6. If all workers are always busy, increase `autovacuum_max_workers`.

After the test, move the new values to `10-production.conf` and run `ALTER SYSTEM RESET` for each of them. Workers share the cost limit. More workers with the same limit do not vacuum faster. Thus do step 3 together with step 6.

`autovacuum_max_workers` cannot be more than `autovacuum_worker_slots`, which is usually 16. After a change to the slots, a restart is necessary.

### 9.3 Find what prevents the removal of dead rows

Vacuum cannot remove a row that an old transaction can still see. If `n_dead_tup` stays high after a vacuum, find the cause:

```sql
SELECT 'session' AS source,
       pid::text || ' ' || coalesce(application_name, '') AS name,
       age(backend_xmin) AS xid_age
FROM pg_stat_activity
WHERE backend_xmin IS NOT NULL
UNION ALL
SELECT 'slot', slot_name, greatest(age(xmin), age(catalog_xmin))
FROM pg_replication_slots
WHERE xmin IS NOT NULL OR catalog_xmin IS NOT NULL
UNION ALL
SELECT 'prepared transaction', gid, age(transaction)
FROM pg_prepared_xacts
UNION ALL
SELECT 'standby', application_name, age(backend_xmin)
FROM pg_stat_replication
WHERE backend_xmin IS NOT NULL
ORDER BY xid_age DESC
LIMIT 10;
```

| Source | Action |
| --- | --- |
| `session` | Ask the owner. Then stop the session with `pg_terminate_backend(pid)` |
| `slot` | If an active slot is physical, find and stop the long query on its standby. If an active slot is logical, correct the delay of its subscriber. If no server uses the slot, remove it with `pg_drop_replication_slot(name)` |
| `prepared transaction` | Ask the owner. Then use `COMMIT PREPARED` or `ROLLBACK PREPARED` |
| `standby` | Find and stop the long query on the standby |

To prevent the problem, set `idle_in_transaction_session_timeout`. Also set `transaction_timeout` for the application roles.

### 9.4 Decrease the size of a table without a stop

**Problem:** You removed 300 million old rows from `orders`. The table still uses 400 GB, but 150 GB is sufficient for the rows.

A usual vacuum makes the space available for new rows, but it does not return it to the operating system. `REPACK (CONCURRENTLY)` is new in 19. It replaces `VACUUM FULL` and the extension `pg_repack` for most tables.

1. Measure the free space in the table:

   ```sql
   CREATE EXTENSION IF NOT EXISTS pgstattuple;
   SELECT pg_size_pretty(table_len) AS size,
          round(approx_free_percent) AS free_percent,
          round(dead_tuple_percent) AS dead_percent
   FROM pgstattuple_approx('orders');
   ```
2. Continue only if `free_percent` is more than 30 and the table will not grow again soon.
3. Make sure that the free disk space is more than the current size of the table and its indexes. The changes during the operation use more space:

   ```sql
   SELECT pg_size_pretty(pg_total_relation_size('orders'));
   ```
4. Make sure that the table agrees with these conditions:
   - It has a primary key or an index that is the replica identity.
   - It is not partitioned. Repack each partition as an individual table.
   - It is not `UNLOGGED`, and it is not a system table.
   - It has no invalid index.
5. Select a quiet period. Make sure that no schema change will start on the table.

   > ⚠️ **CAUTION:** Make sure that no `pg_dump` or long transaction operates when you start step 6. A transaction that started before `REPACK` can see an empty table after it.

   > ⚠️ **CAUTION:** Do not forget the option `CONCURRENTLY`. Without it, `REPACK` locks the table for reads and writes until it is complete.
6. Start the command outside a transaction block:

   ```sql
   SET lock_timeout = '10s';
   SET maintenance_work_mem = '4GB';
   REPACK (CONCURRENTLY, ANALYZE, VERBOSE) orders;
   ```
7. In a second session, monitor the progress:

   ```sql
   SELECT pid, relid::regclass, phase,
          heap_blks_scanned, heap_blks_total, index_rebuild_count
   FROM pg_stat_progress_repack;
   ```
8. During the operation, monitor the free space of the WAL disk and the delay of the standbys. Also monitor `wal_status` in `pg_replication_slots`.
9. Do step 1 again and compare the results.

The command reads and writes in a `SHARE UPDATE EXCLUSIVE` lock. It gets an `ACCESS EXCLUSIVE` lock only for the final exchange of the files. With `lock_timeout`, the command can fail at the end and you must start it again. Without it, the application can wait for the lock.

The command is one long transaction. Thus vacuum cannot remove new dead rows from other tables during this time. For a table of 400 GB, this can be some hours.

The command fails if applications update or delete more than approximately 104 million rows during the operation. The parameter `max_repack_replication_slots` sets the maximum number of concurrent operations. Its default is 5.

**If only the indexes are too large,** do not repack the table. Rebuild the index:

```sql
REINDEX INDEX CONCURRENTLY orders_customer_idx;
```

### 9.5 Prevent transaction ID wraparound

A transaction ID has 32 bits. If vacuum does not freeze old rows in time, the server stops new writes to protect the data. Version 19 gives warnings when less than 100 million IDs are available.

1. Find the age of each database:

   ```sql
   SELECT datname, age(datfrozenxid) AS xid_age,
          mxid_age(datminmxid) AS mxid_age,
          round(100.0 * age(datfrozenxid) / 2147483647, 1) AS percent_used
   FROM pg_database
   ORDER BY xid_age DESC;
   ```
2. Compare `xid_age` with this table:

   | `xid_age` | Status | Action |
   | --- | --- | --- |
   | Less than 250 million | Normal | None |
   | 250 million to 1,000 million | Autovacuum is late | Do section 9.2 and section 9.3 |
   | 1,000 million to 1,600 million | Danger | Do steps 3 to 6 now |
   | More than 1,600 million | Emergency | Do steps 3 to 6. Decrease the write load |
3. Remove the cause that you found with section 9.3.
4. In the database with the highest age, find the oldest tables:

   ```sql
   SELECT c.oid::regclass AS table_name,
          age(c.relfrozenxid) AS xid_age,
          pg_size_pretty(pg_total_relation_size(c.oid)) AS size
   FROM pg_class AS c
   WHERE c.relkind IN ('r', 'm', 't')
   ORDER BY xid_age DESC
   LIMIT 20;
   ```
5. Vacuum each of these tables. In an emergency, do not process the indexes:

   ```sql
   SET vacuum_cost_delay = 0;
   VACUUM (VERBOSE, INDEX_CLEANUP OFF) audit_log_2025_11;
   ```
6. Do step 1 again. The age of the database decreases only when its oldest table is complete.

Use the same limits for `mxid_age`. If this value is the problem, use `mxid_age(c.relminmxid)` in step 4 to find the tables.

Do not use `VACUUM FULL`, `REPACK` or the single-user mode for this problem. They are slower, and some of them use more transaction IDs.

## 10 Change the schema of a busy table

**Problem:** A small `ALTER TABLE` on `orders` waits for a long report query. All new queries wait behind it, and the shop stops for four minutes.

### 10.1 Always set a lock limit

Many `ALTER TABLE` commands get an `ACCESS EXCLUSIVE` lock. While the command waits, it also stops all queries that come after it. Set a short limit and do the command again if it fails:

```sql
SET lock_timeout = '3s';
ALTER TABLE orders ADD COLUMN delivery_note text;
```

If the command fails, find the long transaction with section 12.1. Wait 30 seconds, then run the command again.

### 10.2 Use the safe form of each change

| Change | Unsafe form | Safe form |
| --- | --- | --- |
| Add a column with a default | A volatile default, for example `random()`. It writes the full table again | A constant default. It is immediate |
| Create an index | `CREATE INDEX` | `CREATE INDEX CONCURRENTLY` |
| Remove an index | `DROP INDEX` | `DROP INDEX CONCURRENTLY` |
| Add a foreign key | `ADD CONSTRAINT ... FOREIGN KEY` | Add it with `NOT VALID`, then `VALIDATE CONSTRAINT` |
| Add `NOT NULL` | `SET NOT NULL` | Add the constraint with `NOT VALID`, then `VALIDATE CONSTRAINT` |
| Change the type of a column | `ALTER COLUMN ... TYPE` | New column, copy in batches, then rename. Refer to section 10.4 |

Example for a foreign key and a `NOT NULL` constraint:

```sql
ALTER TABLE order_items
    ADD CONSTRAINT order_items_order_fk
    FOREIGN KEY (order_id) REFERENCES orders (id) NOT VALID;
ALTER TABLE order_items VALIDATE CONSTRAINT order_items_order_fk;

ALTER TABLE orders
    ADD CONSTRAINT orders_customer_nn NOT NULL customer_id NOT VALID;
ALTER TABLE orders VALIDATE CONSTRAINT orders_customer_nn;
```

Run each command in its own transaction. `VALIDATE CONSTRAINT` reads the full table, but applications can read and write during this time.

### 10.3 Create an index on a busy table

1. Set the limits for this session:

   ```sql
   SET statement_timeout = 0;
   SET maintenance_work_mem = '4GB';
   SET max_parallel_maintenance_workers = 4;
   ```
2. Create the index:

   ```sql
   CREATE INDEX CONCURRENTLY orders_customer_created_idx
       ON orders (customer_id, created_at DESC);
   ```
3. Monitor the progress in a second session:

   ```sql
   SELECT phase, blocks_done, blocks_total, lockers_done, lockers_total
   FROM pg_stat_progress_create_index;
   ```
4. Find invalid indexes:

   ```sql
   SELECT indexrelid::regclass AS index_name
   FROM pg_index
   WHERE NOT indisvalid;
   ```
5. If the new index is invalid, remove it with `DROP INDEX CONCURRENTLY`. Then start again from step 2.

An invalid index makes writes slower, but queries do not use it.

### 10.4 Change a primary key from integer to bigint

**Problem:** `orders.id` has the type `integer`. The maximum is 2,147,483,647 and the last value is 1.9 billion. When the sequence reaches the maximum, all new orders fail.

1. Find all sequences that are more than 70% full:

   ```sql
   SELECT s.schemaname, s.sequencename, s.last_value,
          a.attrelid::regclass AS table_name, a.attname,
          format_type(a.atttypid, NULL) AS column_type,
          round(100.0 * s.last_value /
              least(s.max_value,
                    CASE a.atttypid
                        WHEN 'int2'::regtype THEN 32767
                        WHEN 'int4'::regtype THEN 2147483647
                        ELSE s.max_value
                    END), 1) AS percent_used
   FROM pg_sequences AS s
   JOIN pg_depend AS d
     ON d.classid = 'pg_class'::regclass
    AND d.objid = format('%I.%I', s.schemaname, s.sequencename)::regclass
    AND d.refclassid = 'pg_class'::regclass
    AND d.deptype IN ('a', 'i')
   JOIN pg_attribute AS a
     ON a.attrelid = d.refobjid AND a.attnum = d.refobjsubid
   WHERE s.last_value IS NOT NULL
   ORDER BY percent_used DESC;
   ```
2. Change the columns that refer to `orders.id` first, for example `order_items.order_id`. Use steps 3 to 9 for each of them. The last table in this section gives the changes.
3. Add the new column and a trigger that fills it:

   ```sql
   SET lock_timeout = '3s';
   ALTER TABLE orders ADD COLUMN id_new bigint;
   
   CREATE FUNCTION orders_copy_id() RETURNS trigger
   LANGUAGE plpgsql AS $$
   BEGIN
       NEW.id_new := NEW.id;
       RETURN NEW;
   END;
   $$;
   
   CREATE TRIGGER orders_copy_id
       BEFORE INSERT OR UPDATE ON orders
       FOR EACH ROW EXECUTE FUNCTION orders_copy_id();
   
   RESET lock_timeout;
   ```
4. Copy the old values in batches. Run this command outside a transaction block:

   ```sql
   DO $$
   DECLARE
       c_step constant bigint := 10000;
       v_from bigint;
       v_max bigint;
   BEGIN
       SELECT min(id) - 1, max(id) INTO v_from, v_max FROM orders;
       WHILE v_from < v_max LOOP
           UPDATE orders SET id_new = id
           WHERE id > v_from AND id <= v_from + c_step
             AND id_new IS NULL;
           COMMIT;
           PERFORM pg_sleep(0.05);
           v_from := v_from + c_step;
       END LOOP;
   END;
   $$;
   ```
5. Monitor the disk space and the delay of the standbys. If the delay increases, stop the command. You can start it again, because it does not change completed rows.
6. Create the unique index:

   ```sql
   CREATE UNIQUE INDEX CONCURRENTLY orders_id_new_idx ON orders (id_new);
   ```

   If this command fails, remove the invalid index with `DROP INDEX CONCURRENTLY orders_id_new_idx`. Then do step 6 again.
7. Add the `NOT NULL` constraint:

   ```sql
   ALTER TABLE orders
       ADD CONSTRAINT orders_id_new_nn NOT NULL id_new NOT VALID;
   ALTER TABLE orders VALIDATE CONSTRAINT orders_id_new_nn;
   ```

   > ⚠️ **CAUTION:** Before step 8, make sure that no view or function uses `orders.id`. A view continues to use the old column after the rename.
8. Exchange the columns in one short transaction:

   ```sql
   BEGIN;
   SET LOCAL lock_timeout = '3s';
   LOCK TABLE orders, order_items IN ACCESS EXCLUSIVE MODE;
   
   ALTER TABLE order_items DROP CONSTRAINT order_items_order_fk;
   DROP TRIGGER orders_copy_id ON orders;
   ALTER TABLE orders DROP CONSTRAINT orders_pkey;
   ALTER TABLE orders ALTER COLUMN id DROP DEFAULT;
   ALTER TABLE orders ALTER COLUMN id DROP NOT NULL;
   ALTER TABLE orders RENAME COLUMN id TO id_old;
   ALTER TABLE orders RENAME COLUMN id_new TO id;
   ALTER TABLE orders
       ADD CONSTRAINT orders_pkey PRIMARY KEY USING INDEX orders_id_new_idx;
   
   ALTER SEQUENCE orders_id_seq AS bigint OWNED BY orders.id;
   ALTER TABLE orders
       ALTER COLUMN id SET DEFAULT nextval('orders_id_seq');
   
   ALTER TABLE order_items
       ADD CONSTRAINT order_items_order_fk
       FOREIGN KEY (order_id) REFERENCES orders (id) NOT VALID;
   COMMIT;
   ```
9. Validate the foreign key:

   ```sql
   ALTER TABLE order_items VALIDATE CONSTRAINT order_items_order_fk;
   ```
10. After one week, remove `id_old` and the function `orders_copy_id`.
11. Remove the bloat that step 4 caused. Refer to section 9.4.

This example uses a `serial` column. For an identity column, change step 8:

- Replace `DROP DEFAULT` with `DROP IDENTITY`.
- Replace the `ALTER SEQUENCE` and `SET DEFAULT` commands with `ADD GENERATED BY DEFAULT AS IDENTITY`.
- Before `COMMIT`, set the sequence to the highest `id` with `setval`.

For a column that refers to the key, for example `order_items.order_id`, change the steps as follows:

| Step | Change |
| --- | --- |
| 4 | Use the primary key of `order_items` for the batches, not `order_id`. Set `order_id_new = order_id` |
| 6 | Create a usual index, not a unique index: `CREATE INDEX CONCURRENTLY order_items_order_id_new_idx ON order_items (order_id_new)` |
| 6 | Create each other index that contains the old column again, with the new column |
| 7 | Do this step only if the old column is `NOT NULL` |
| 8 | Keep `BEGIN`, `SET LOCAL`, `LOCK TABLE` and `COMMIT`. Between them, drop the foreign key and the trigger. Remove `NOT NULL` from the old column. Rename the two columns. Add the foreign key again. Do not use the commands for the primary key, the default and the sequence |

### 10.5 Remove old data with partitions

The table `audit_log` has one partition for each month. To remove a month, do not use `DELETE`. It is slow and causes bloat.

1. Detach the partition:

   ```sql
   ALTER TABLE audit_log
       DETACH PARTITION audit_log_2025_11 CONCURRENTLY;
   ```
2. On `bak1`, save the data, if a rule makes this necessary:

   ```bash
   ssh pg-a 'pg_dump -d shop --table=public.audit_log_2025_11 --format=custom' \
     > /backup/archive/audit_log_2025_11.dump
   ```
3. Make sure that this command reads the full dump without an error:

   ```bash
   pg_restore --file=/dev/null /backup/archive/audit_log_2025_11.dump
   ```

   > ⚠️ **CAUTION:** Make sure that step 3 is successful before you do step 4. Step 4 permanently removes the data.
4. Remove the table:

   ```sql
   DROP TABLE audit_log_2025_11;
   ```
5. Create the partitions for the next three months:

   ```sql
   SET ROLE shop_owner;
   SET lock_timeout = '3s';
   CREATE TABLE audit_log_2027_03 PARTITION OF audit_log
       FOR VALUES FROM ('2027-03-01') TO ('2027-04-01');
   RESET lock_timeout;
   RESET ROLE;
   ```

If step 1 stops before it is complete, run `ALTER TABLE audit_log DETACH PARTITION audit_log_2025_11 FINALIZE`.

Step 1 fails if the table has a default partition. In that case, use the form without `CONCURRENTLY` and a short `lock_timeout`.

## 11 Find and correct slow queries

**Problem:** The page “My orders” was fast for a year. After the last sale, it became slow. It takes 4 seconds.

### 11.1 Find the queries that use the most time

1. In the database `shop`, create the extension:

   ```sql
   CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
   ```
2. Find the queries with the highest total time:

   ```sql
   SELECT queryid, calls,
          round(total_exec_time::numeric / 1000) AS total_seconds,
          round(mean_exec_time::numeric, 1) AS mean_ms,
          rows / greatest(calls, 1) AS rows_per_call,
          shared_blks_read, temp_blks_written,
          left(query, 80) AS query
   FROM pg_stat_statements
   WHERE dbid = (SELECT oid FROM pg_database
                 WHERE datname = current_database())
   ORDER BY total_exec_time DESC
   LIMIT 15;
   ```
3. Select the query with the largest effect. A query of 5 ms that runs 10 million times can be more important than a query of 30 seconds.
4. After a correction, set the counters to zero. Then compare the new values:

   ```sql
   SELECT pg_stat_statements_reset();
   ```

### 11.2 Read the plan

> ⚠️ **CAUTION:** `EXPLAIN ANALYZE` runs the query. For `INSERT`, `UPDATE` or `DELETE`, put it between `BEGIN` and `ROLLBACK`.

Use the real values of a slow call. `IO` is a new option in 19:

```sql
EXPLAIN (ANALYZE, BUFFERS, IO, SETTINGS)
SELECT id, created_at, total_amount, status
FROM orders
WHERE customer_id = 8812345
ORDER BY created_at DESC
LIMIT 20;
```

| What you see in the plan | Cause | Action |
| --- | --- | --- |
| `Seq Scan` with a large `Rows Removed by Filter` | No applicable index | Create an index. Refer to section 10.3 |
| `Index Scan` with a large `Rows Removed by Filter` | The index does not contain all conditions | Add a column to the index |
| The estimated rows and the actual rows differ by more than 10 times | Old or insufficient statistics | Do section 11.3 |
| `Sort Method: external merge` | `work_mem` is too small | Increase it for the role or add an index with the correct order |
| `Heap Fetches` is large in an `Index Only Scan` | The visibility map is old | Vacuum the table |
| Many `shared read` blocks and a long I/O time | Data is not in the memory | Read fewer rows, or increase the memory |

For the example, the index `orders_customer_created_idx` from section 10.3 is the solution. It gives the rows in the correct order, and the query reads only 20 of them.

### 11.3 Correct the row estimates

The planner thinks that columns are independent. For `country` and `currency` this is not true. Thus the estimate is too low.

1. Update the statistics and examine the plan again:

   ```sql
   ANALYZE orders;
   ```
2. If the values of one column are not equally frequent, increase its statistics target:

   ```sql
   ALTER TABLE orders ALTER COLUMN status SET STATISTICS 1000;
   ANALYZE orders (status);
   ```
3. If two columns are related, create extended statistics:

   ```sql
   CREATE STATISTICS orders_country_currency (dependencies, ndistinct, mcv)
       ON country, currency FROM orders;
   ANALYZE orders;
   ```

### 11.4 Keep a good plan

**Problem:** After each night load, the planner selects a bad join method for one report. You cannot change the report tool.

Version 19 supplies two modules for this. `pg_plan_advice` writes and applies the advice. `pg_stash_advice` keeps the advice for each query identifier.

Use this only when sections 11.2 and 11.3 do not correct the problem. Advice does not change when the data changes.

1. Add the modules to `10-production.conf`, then restart PostgreSQL:

   ```ini
   shared_preload_libraries = 'pg_stat_statements, pg_plan_advice, pg_stash_advice'
   ```
2. Create the extension that keeps the advice:

   ```sql
   CREATE EXTENSION pg_stash_advice;
   ```
3. When the plan is good, get the query identifier and the advice:

   ```sql
   EXPLAIN (VERBOSE, PLAN_ADVICE)
   SELECT c.region, sum(o.total_amount)
   FROM orders AS o
   JOIN customers AS c ON c.id = o.customer_id
   WHERE o.created_at >= '2026-12-01'
   GROUP BY c.region;
   ```
4. If the plan is bad now, get the good plan in your session. For example, use `SET enable_nestloop = off`.
5. Copy only the necessary lines from `Generated Plan Advice`. Less advice gives the planner more freedom.
6. Save the advice with the query identifier:

   ```sql
   SELECT pg_create_advice_stash('reports');
   SELECT pg_set_stashed_advice(
       'reports',
       5179284411207113847,
       'JOIN_ORDER(o c) HASH_JOIN(c)');
   ```
7. Use the advice only for the report role:

   ```sql
   ALTER ROLE report_user IN DATABASE shop
       SET pg_stash_advice.stash_name = 'reports';
   ```
8. Connect again as `report_user` and run `EXPLAIN` on the query.
9. Make sure that each line in `Supplied Plan Advice` ends with `/* matched */`.
10. Do a check of the list each quarter. To remove one item, save `NULL` as its advice:

    ```sql
    SELECT * FROM pg_get_advice_stash_contents('reports');
    SELECT pg_set_stashed_advice('reports', 5179284411207113847, NULL);
    ```

The server keeps the advice on the disk and loads it after a restart. Each user can read the text of the advice. Thus do not write secret data in it.

The advice controls scans, joins and parallel plans. It does not control the aggregation method.

## 12 Correct incidents

### 12.1 Sessions wait for a lock

**Symptoms:** Many sessions have the wait event type `Lock`. The log contains `still waiting for`.

1. Find the sessions that block other sessions:

   ```sql
   SELECT w.pid AS waiting_pid,
          left(w.query, 50) AS waiting_query,
          (SELECT now() - min(l.waitstart) FROM pg_locks AS l
           WHERE l.pid = w.pid AND NOT l.granted) AS waiting_time,
          b.pid AS blocking_pid,
          b.usename, b.application_name, b.state,
          now() - b.xact_start AS blocking_xact_time,
          left(b.query, 50) AS blocking_last_query
   FROM pg_stat_activity AS w
   CROSS JOIN LATERAL unnest(pg_blocking_pids(w.pid)) AS x(pid)
   JOIN pg_stat_activity AS b ON b.pid = x.pid
   ORDER BY blocking_xact_time DESC;
   ```
2. Find the first cause. It is a `blocking_pid` that does not appear as a `waiting_pid`.
3. If its state is `active`, cancel its query:

   ```sql
   SELECT pg_cancel_backend(41873);
   ```
4. If its state is `idle in transaction`, stop the session:

   ```sql
   SELECT pg_terminate_backend(41873);
   ```
5. Do step 1 again. The result must have no rows.
6. Find the application that kept the transaction open, and correct it.

If an `ALTER TABLE` waits, cancel that command first. The other queries then continue immediately.

To find which types of lock wait most, use the view `pg_stat_lock`, which is new in 19. It counts only waits that are longer than `deadlock_timeout` and that end with the lock:

```sql
SELECT locktype, waits, round(wait_time::numeric / 1000) AS wait_seconds
FROM pg_stat_lock
WHERE waits > 0
ORDER BY wait_time DESC;
```

### 12.2 The WAL directory fills the disk

**Symptoms:** The size of `pg_wal` increases continuously. When the disk is full, PostgreSQL stops.

> ⚠️ **CAUTION:** Do not remove files from `pg_wal` manually. The server can then be impossible to start, and you lose data. Increase the size of the disk or correct the cause.

1. Find the slots that keep WAL:

   ```sql
   SELECT slot_name, slot_type, active, wal_status,
          inactive_since, invalidation_reason,
          pg_size_pretty(pg_wal_lsn_diff(
              pg_current_wal_lsn(), restart_lsn)) AS kept_wal
   FROM pg_replication_slots
   ORDER BY restart_lsn;
   ```
2. Find archive problems:

   ```sql
   SELECT last_archived_time, last_failed_wal, last_failed_time
   FROM pg_stat_archiver;
   ```

   > ⚠️ **CAUTION:** Before you do step 3, make sure that no server uses the slot. You cannot get a removed slot back.
3. If a slot has `active = f` and no server uses it, remove it:

   ```sql
   SELECT pg_drop_replication_slot('old_report_slot');
   ```
4. If the archive fails, read the error in the server log. Correct the cause, for example a full archive disk.
5. Start a checkpoint, which removes the WAL files that are not necessary:

   ```sql
   CHECKPOINT;
   ```
6. If the server stopped because the disk is full, increase the size of the volume. Then start the server and do steps 1 to 5.
7. Set `max_slot_wal_keep_size` to prevent the problem. Refer to section 4.2.

With this limit, the server can invalidate a slot that is too far behind. This is better than a stop of the primary. The `wal_status` of the slot is then `lost`.

A standby with a `restore_command` can read the missing WAL from the archive. After it has all the WAL, remove its slot and create it again. A subscriber with a lost slot must copy its data again.

If you cannot increase the volume, move a file that is not part of PostgreSQL to a different disk.

### 12.3 No connections are available

**Symptoms:** Clients receive `sorry, too many clients already`.

1. Connect as a superuser on the local socket. PostgreSQL keeps 3 connections for superusers.
2. Find who uses the connections:

   ```sql
   SELECT usename, application_name, client_addr, state,
          count(*), max(now() - state_change) AS longest_time
   FROM pg_stat_activity
   WHERE backend_type = 'client backend'
   GROUP BY 1, 2, 3, 4
   ORDER BY count(*) DESC;
   ```
3. Close the sessions that are idle for more than 10 minutes:

   ```sql
   SELECT pg_terminate_backend(pid)
   FROM pg_stat_activity
   WHERE backend_type = 'client backend'
     AND state = 'idle'
     AND usename = 'app_orders'
     AND state_change < now() - interval '10 minutes';
   ```
4. If most sessions are `active`, the cause is slow queries or locks. Do section 12.1.
5. Put a pooler such as PgBouncer between the applications and the server.
6. Give each login role a `CONNECTION LIMIT`. Then one application cannot use all the connections.

Do not only increase `max_connections`. More active sessions than approximately 4 for each CPU core usually make the server slower.

### 12.4 A checksum error occurs

**Symptoms:** The log contains `invalid page in block` or `page verification failed`.

1. If a standby is available and has no error, move the service to it. Refer to section 7.3.

   > ⚠️ **CAUTION:** Do not start a repair before you have the copy from step 2. A repair can remove data that is possible to recover.
2. If the power of the damaged server was off, do steps 3 and 4 of section 7.4 first. Stop PostgreSQL. Then make a copy of its full data directory on a different disk.
3. Do a check of the disk, the controller and the memory. Read the kernel log with `sudo journalctl -k`.
4. Find all damaged files while the server is stopped:

   ```bash
   /usr/lib/postgresql/19/bin/pg_checksums --check \
     -D /var/lib/postgresql/19/main
   ```
5. If you did step 1, do not start the damaged server. Make it a standby with the second procedure below. Then go to step 9.
6. If there is no standby, replace the defective hardware. If you did step 4 of section 7.4, write `auto` in `start.conf` again. Then start PostgreSQL.
7. Connect to the database of the damaged file. Find the relation, for example for the file `base/16385/16999`:

   ```sql
   SELECT pg_filenode_relation(0, 16999);
   ```
8. If the relation is an index, run `REINDEX INDEX`. If it is a table, do the third procedure below.
9. On the primary, do a check of the tables and indexes:

   ```bash
   /usr/lib/postgresql/19/bin/pg_amcheck --all --install-missing \
     --heapallindexed --jobs=4
   ```

**To make the damaged server a standby:** Do not use `pg_rewind`, because it does not repair damaged pages.

1. Replace the defective hardware.
2. On `pg-b`, do step 1 of section 7.4.
3. On `pg-a`, do steps 3 to 5 of section 7.4.
4. On `pg-a`, make a full copy with the last commands of section 7.4.
5. Do steps 10 and 11 of section 7.4.

**To recover a damaged table:**

1. Stop the applications that write to the table.
2. Do steps 2 to 6 of section 6.4, but do not set `recovery_target_time`.
3. On the restored cluster, wait until `SELECT pg_is_in_recovery()` returns `f`.
4. Make sure that the restored table is correct.

   > ⚠️ **CAUTION:** Make sure that you have the copy of the damaged data directory. Step 5 permanently removes the damaged table.
5. Remove the damaged table from production with `DROP TABLE ... CASCADE`.
6. Do steps 11 to 14 of section 6.4. Then start the applications.

If `pg_checksums` reports `cluster must be shut down`, the server did not stop correctly. In that case, continue with step 5 or step 6 of the first procedure.

The parameter `ignore_checksum_failure` lets you read other rows from a damaged table. Use it only on the copy, and only if no backup has the data.

### 12.5 The kernel stops a PostgreSQL process

**Symptoms:** The log contains `was terminated by signal 9: Killed`. All sessions close, and PostgreSQL does a crash recovery.

1. Make sure that the cause is the memory:

   ```bash
   sudo journalctl -k | grep -i 'out of memory'
   ```
2. In the PostgreSQL log, find the query of the process that stopped.
3. Decrease `work_mem` or the number of sessions. Refer to section 4.2.
4. Prevent the memory overcommit of the kernel:

   ```bash
   printf 'vm.overcommit_memory = 2\nvm.overcommit_ratio = 90\n' \
     | sudo tee /etc/sysctl.d/31-postgresql-memory.conf
   sudo sysctl --system
   ```

After step 4, a query that asks for too much memory gets an error. The other sessions continue. Do a test of this change first, because it has an effect on all programs on the server.

## 13 Monitor the system

### 13.1 Set alarms

These limits are a start for the example system. Adjust them after one month of data.

| Signal | Source | Warning | Critical | Section |
| --- | --- | --- | --- | --- |
| Free space on the data and WAL disks | Operating system | 25% | 10% | 12.2 |
| Age of the last archived WAL file | `pg_stat_archiver` | 5 minutes | 15 minutes | 6.2 |
| Age of the last good backup | Backup log | 26 hours | 50 hours | 6.3 |
| Replay delay of the standby | `pg_stat_replication` | 256 MB | 2 GB | 7.2 |
| WAL that an inactive slot keeps | `pg_replication_slots` | 20 GB | 80 GB | 12.2 |
| Connections in use | `pg_stat_activity` | 80% | 90% | 12.3 |
| Longest open transaction | `pg_stat_activity` | 10 minutes | 60 minutes | 9.3 |
| Sessions that wait for a lock | `pg_stat_activity` | 5 | 20 | 12.1 |
| Transaction ID age | `pg_database` | 500 million | 1,000 million | 9.5 |
| Checksum failures | `pg_stat_database` | None | 1 | 12.4 |
| Integer sequences | `pg_sequences` | 70% | 85% | 10.4 |

### 13.2 Collect the signals with one query

Run this query each minute as the role `monitor`:

```sql
SELECT
    (SELECT count(*) FROM pg_stat_activity
     WHERE backend_type = 'client backend') AS connections,
    (SELECT count(*) FROM pg_stat_activity
     WHERE wait_event_type = 'Lock') AS lock_waits,
    (SELECT coalesce(extract(epoch FROM max(now() - xact_start)), 0)::int
     FROM pg_stat_activity
     WHERE backend_type = 'client backend') AS longest_xact_s,
    (SELECT max(age(datfrozenxid)) FROM pg_database) AS xid_age,
    (SELECT coalesce(max(pg_wal_lsn_diff(
         pg_current_wal_lsn(), restart_lsn)), 0)
     FROM pg_replication_slots WHERE NOT active) AS inactive_slot_bytes,
    (SELECT coalesce(max(pg_wal_lsn_diff(
         pg_current_wal_lsn(), replay_lsn)), 0)
     FROM pg_stat_replication) AS replay_delay_bytes,
    (SELECT extract(epoch FROM now() - last_archived_time)::int
     FROM pg_stat_archiver) AS archive_age_s,
    (SELECT coalesce(sum(checksum_failures), 0)
     FROM pg_stat_database) AS checksum_failures;
```

The query operates only on the primary, because a standby cannot return `pg_current_wal_lsn()`.

### 13.3 Do the routine tasks

| Frequency | Task | Section |
| --- | --- | --- |
| Each day | Make sure that the backup and its check are successful | 6.3 |
| Each day | Read the `ERROR`, `FATAL` and `PANIC` messages in the log | 12 |
| Each week | Examine the 15 queries with the highest total time | 11.1 |
| Each week | Examine the tables with the highest autovacuum score | 9.1 |
| Each month | Do a restore test | 6.5 |
| Each month | Find invalid indexes and full sequences | 10.3, 10.4 |
| Each month | Create new partitions and remove old partitions | 10.5 |
| Each quarter | Install the minor release | 13.4 |
| Each quarter | Do a planned switchover | 7.6 |
| Each quarter | Remove roles that nobody uses, and examine the plan advice | 5.1, 11.4 |

### 13.4 Install a minor release

A minor release, for example 19.1, corrects errors and security problems. It does not change the data format.

1. Read the release notes. Some releases have more steps, for example the rebuild of an index.
2. Install the package on the standby. The package can restart the server automatically.
3. Make sure that the standby operates correctly for one day.
4. Do a planned switchover. Refer to section 7.6.
5. Install the package on the old primary, which is now the standby.
6. Make sure that the two servers show the same version with `SELECT version()`.

## 14 Terms and sources

### 14.1 Technical terms

This guide uses ASD-STE100 Simplified Technical English. PostgreSQL names and the terms in this table are technical names and technical verbs.

| Term | Meaning in this guide |
| --- | --- |
| Archive | The directory that keeps copies of all WAL files |
| Bloat | Space in a table or index that contains no useful rows |
| Cluster | All databases that one PostgreSQL server controls |
| Cutover | The time when the applications move to the new server |
| Dead row | An old version of a row that no transaction can see |
| Failover | The change of a standby to the primary after a failure |
| LSN | A position in the WAL |
| Pooler | A program that shares server connections between many clients |
| Primary | The server that accepts writes |
| Promote | To change a standby into a primary |
| Replay | To apply WAL records on a standby |
| Slot | An object that keeps WAL for a standby or a subscriber |
| Standby | A server that applies the WAL of the primary |
| Switchover | A planned exchange of the primary and the standby |
| WAL | Write-ahead log, which records each change before the data files change |
| Drop | To remove a database object with a DROP command |

### 14.2 Sources

- [Release notes for PostgreSQL 19](https://www.postgresql.org/docs/current/release-19.html)
- [pg\_upgrade](https://www.postgresql.org/docs/current/pgupgrade.html)
- [REPACK](https://www.postgresql.org/docs/current/sql-repack.html)
- [WAIT FOR](https://www.postgresql.org/docs/current/sql-wait.html)
- [pg\_plan\_advice](https://www.postgresql.org/docs/current/pgplanadvice.html) and [pg\_stash\_advice](https://www.postgresql.org/docs/current/pgstashadvice.html)
- [Vacuum parameters](https://www.postgresql.org/docs/current/runtime-config-vacuum.html), [WAL parameters](https://www.postgresql.org/docs/current/runtime-config-wal.html), [replication parameters](https://www.postgresql.org/docs/current/runtime-config-replication.html) and [resource parameters](https://www.postgresql.org/docs/current/runtime-config-resource.html)
- [Replication of sequences](https://www.postgresql.org/docs/19/logical-replication-sequences.html) and [CREATE PUBLICATION](https://www.postgresql.org/docs/current/sql-createpublication.html)
- [Statistics views](https://www.postgresql.org/docs/current/monitoring-stats.html) and [progress views](https://www.postgresql.org/docs/current/progress-reporting.html)
- [Data checksums](https://www.postgresql.org/docs/current/checksums.html)
