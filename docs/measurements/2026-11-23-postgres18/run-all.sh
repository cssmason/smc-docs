#!/usr/bin/env bash
# Runs every measurement from scratch and keeps what each prints in results/. Up to d21 this took about three hours on
# the machine in the report; the ones added since have not been run in one go (d31 alone takes about fifteen minutes).
# Needs: PostgreSQL 18 with pg_bigm, a superuser "postgres" reachable over the local socket, and a scratch database (see lib.sh).
set -euo pipefail
cd "$(dirname "$0")"; . ./lib.sh; mkdir -p results gen
{
  echo "date: $(date -u +%Y-%m-%dT%H:%MZ)"
  echo "cpu: $(nproc) vCPU; memory: $(awk '/MemTotal/{printf "%.1f GB", $2 / 1048576}' /proc/meminfo)"
  psqlm "-At -c \"SELECT version()\""
  psqlm "-At -c \"SELECT name || ' = ' || setting || coalesce(' ' || unit, '') FROM pg_settings WHERE name IN ('shared_buffers', 'fsync', 'synchronous_commit', 'wal_level', 'max_wal_size', 'checkpoint_timeout', 'data_checksums', 'autovacuum', 'autovacuum_naptime', 'max_parallel_maintenance_workers', 'work_mem', 'maintenance_work_mem', 'wal_sync_method', 'full_page_writes', 'default_transaction_isolation') ORDER BY name\""
  echo "pg_test_fsync, one 8 kB write:$(as_pg "cd /tmp && $PGBIN/pg_test_fsync -s 2 -f \$($PGBIN/psql -X -At -p $PGPORT -U $PGSUPER -d $MDB -c 'SHOW data_directory')/pg_test_fsync.out" 2>&1 | grep -E '^\s+fdatasync' | head -1 | tr -s ' ')"
} > results/environment.txt
for s in ${ONLY:-d1-run d1-plans d1-more d1-policy-set d2-run d2-more d3-run d4-run d5-run d6-run d7-run d8-run d9-run d10-run d11-run d12-run d12-more d13-run d13-more d14-run d15-run d16-run d17-run d17-more d17-rules d18-run d19-run d20-run d21-run d22-run d23-run d24-run d25-run d26-run d27-run d28-run d29-run d30-run d31-run}; do
  echo "== $s"; ./$s.sh > results/$s.txt 2>&1 || { echo "$s failed, see results/$s.txt"; exit 1; }
done
