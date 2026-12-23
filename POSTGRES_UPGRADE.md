# Upgrading PostgreSQL 17 to 19 (Docker Compose)

The provided `docker-compose.yml` moved from `postgis/postgis:17-3.5` to
`postgis/postgis:19-3.7`. PostgreSQL cannot open data from an older major
version, so existing installs move their data with a dump and restore. New
installs need none of this.

| | Before | After |
| --- | --- | --- |
| Image | `postgis/postgis:17-3.5` | `postgis/postgis:19-3.7` |
| Host directory | `./.postgres` | `./.postgres-data` |
| Container path | `/var/lib/postgresql/data` | `/var/lib/postgresql` (data in `19/docker`) |

PostgreSQL 18 and later images refuse to start when something is mounted at
the old `/var/lib/postgresql/data` path, hence the new mount. The old
`./.postgres` directory is not modified, so a rollback stays possible.

> [!WARNING]
> Do not just pull the new `docker-compose.yml` and run `docker compose up`.
> PostgreSQL 19 would start with an empty `./.postgres-data`, and CaseManager
> would run on a new, empty database. Your data is still in `./.postgres`;
> follow the steps below to move it.

The app is down from the dump until the restore is checked. That usually
takes minutes.

## Before you start

- Run all commands in the directory with `docker-compose.yml` and `.env`.
- Free disk space: about twice the size of `./.postgres` (`du -sh .postgres`).
- The dump contains all case and user data. Keep it as safe as the database
  itself, and delete it at the end.

Load the settings and define the dump options:

```sh
set -a; . ./.env; set +a
echo "$CASE_DB_USER / $CASE_DB"

# The old image also installed PostGIS topology, fuzzystrmatch and the TIGER
# geocoder. CaseManager uses none of them, and PostGIS 3.7 no longer ships
# the TIGER geocoder, so restoring it would fail.
DUMP_OPTS="-Fc --exclude-extension=postgis_topology --exclude-extension=postgis_tiger_geocoder --exclude-extension=fuzzystrmatch --exclude-schema=topology --exclude-schema=tiger --exclude-schema=tiger_data"
```

## 1. Optional: rehearse without downtime

This tests the restore against a throwaway PostgreSQL 19 container while the
app keeps running.

```sh
docker compose exec -T postgres-db \
  pg_dump -U "$CASE_DB_USER" -d "$CASE_DB" $DUMP_OPTS > rehearsal.dump

docker run -d --name pg19-rehearsal \
  -e POSTGRES_USER="$CASE_DB_USER" -e POSTGRES_PASSWORD=rehearsal \
  -e POSTGRES_DB="$CASE_DB" postgis/postgis:19-3.7

# repeat until "accepting connections"
docker exec pg19-rehearsal pg_isready -U "$CASE_DB_USER"

docker exec -i pg19-rehearsal \
  pg_restore -U "$CASE_DB_USER" -d "$CASE_DB" \
  --no-owner --exit-on-error --single-transaction \
  < rehearsal.dump && echo "REHEARSAL OK"

docker rm -f pg19-rehearsal
rm rehearsal.dump
```

If this prints `REHEARSAL OK`, the real migration will work the same way.

## 2. Stop the app and dump

Do this with the old `docker-compose.yml` still in place.

```sh
docker compose stop core

docker compose exec -T postgres-db \
  pg_dump -U "$CASE_DB_USER" -d "$CASE_DB" $DUMP_OPTS > casemanager-pg17.dump
ls -lh casemanager-pg17.dump
```

Record the row counts:

```sh
cat > count-rows.sql <<'SQL'
SELECT table_schema || '.' || table_name AS table,
       (xpath('/row/c/text()',
              query_to_xml(format('SELECT count(*) AS c FROM %I.%I',
                                  table_schema, table_name),
                           false, true, '')))[1]::text::bigint AS rows
FROM information_schema.tables
WHERE table_schema IN ('public', 'private')
  AND table_type = 'BASE TABLE'
  AND table_name <> 'spatial_ref_sys'
ORDER BY 1;
SQL

docker compose exec -T postgres-db \
  psql -U "$CASE_DB_USER" -d "$CASE_DB" -At -F ' ' < count-rows.sql > rows-before.txt
wc -l rows-before.txt
```

## 3. Switch to the new `docker-compose.yml`

```sh
docker compose down    # removes containers only, not ./.postgres or the uploads volume
cp docker-compose.yml docker-compose.yml.pg17
git pull               # or copy the new docker-compose.yml from the repository
```

If you maintain your own `docker-compose.yml`, make these changes to the
`postgres-db` service instead and leave the rest (`restart`, `expose`, the
`ssl` `command`) as it is:

```yaml
  postgres-db:
    image: postgis/postgis:19-3.7
    environment:
      - POSTGRES_USER=$CASE_DB_USER
      - POSTGRES_PASSWORD=$CASE_DB_PASSWORD
      - POSTGRES_DB=$CASE_DB
    volumes:
      - ./.postgres-data:/var/lib/postgresql
```

## 4. Start PostgreSQL 19 and restore

```sh
docker compose up -d postgres-db

# repeat until "accepting connections"
docker compose exec postgres-db pg_isready -U "$CASE_DB_USER"

docker compose exec -T postgres-db \
  psql -U "$CASE_DB_USER" -d "$CASE_DB" \
  -c 'SHOW server_version' -c 'SHOW ssl' -c 'SELECT postgis_lib_version()'
```

Expect version 19, `ssl` `on`, and PostGIS 3.7. Then restore:

```sh
docker compose exec -T postgres-db \
  pg_restore -U "$CASE_DB_USER" -d "$CASE_DB" \
  --no-owner --exit-on-error --single-transaction \
  < casemanager-pg17.dump && echo "RESTORE OK"

docker compose exec -T postgres-db \
  psql -U "$CASE_DB_USER" -d "$CASE_DB" -c 'ANALYZE'
```

If the restore fails, nothing is half-written, because it runs as a single
transaction. Fix the error, then start over with an empty new directory:

```sh
docker compose down
rm -rf ./.postgres-data     # the NEW directory only, never ./.postgres
```

## 5. Compare the data

```sh
docker compose exec -T postgres-db \
  psql -U "$CASE_DB_USER" -d "$CASE_DB" -At -F ' ' < count-rows.sql > rows-after.txt
diff rows-before.txt rows-after.txt && echo "ROW COUNTS MATCH"
```

## 6. Start the app

```sh
docker compose up -d core
docker compose logs -f core
```

Migrations run at startup; there should be none pending. Log in, open a few
cases, and check the map and an attachment.

## Rollback

This works as long as `./.postgres` still exists:

```sh
docker compose down
mv docker-compose.yml.pg17 docker-compose.yml
docker compose up -d
```

Anything written after the switch to PostgreSQL 19 is lost.

## Clean up

After running on PostgreSQL 19 for a while without problems:

```sh
rm casemanager-pg17.dump rows-before.txt rows-after.txt count-rows.sql docker-compose.yml.pg17
sudo rm -rf ./.postgres    # owned by the container's postgres user
```

## Separate positions database

If `POS_DATABASE_URL` points to another database on the same server, repeat
steps 2, 4 and 5 for it, changing `-d`. If `POS_DATABASE_URL` is not set, the
app uses the main database and nothing extra is needed.
