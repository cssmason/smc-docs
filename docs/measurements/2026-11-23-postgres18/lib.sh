# shellcheck shell=bash
# Helpers for the measurements. Everything runs as the OS user postgres over the local socket (trust),
# against a scratch database, on the PostgreSQL the caller points at.
PGBIN=${PGBIN:-/opt/pg18/bin}
PGPORT=${PGPORT:-5432}
MDB=${MDB:-smc_measure}
STAGE=${STAGE:-/tmp/smc-measure}
mkdir -p "$STAGE"; chmod a+rwx "$STAGE"
PGSUPER=${PGSUPER:-postgres}
# AS_PG=su (default): run psql and pgbench as the OS user postgres over the local socket.
# AS_PG=direct: run them as the current user; the connection comes from the PG* environment variables (not tried).
if [ "${AS_PG:-su}" = direct ]; then as_pg() { bash -c "$1"; }; else as_pg() { su postgres -s /bin/bash -c "$1"; }; fi
psqlm() { as_pg "$PGBIN/psql -X -q -v ON_ERROR_STOP=1 -p $PGPORT -U $PGSUPER -d $MDB $*"; }
# run a file that sits next to the scripts (copied so the postgres OS user can read it)
psqlf() { cp "$1" "$STAGE/"; chmod a+r "$STAGE/$(basename "$1")"; shift_file=$(basename "$1"); shift; psqlm "-f $STAGE/$shift_file $*"; }
# pgbench with one custom script; prints "tps latency_ms"
bench() { # bench <file> <clients> <seconds> [extra pgbench args]
  local f=$1 c=$2 t=$3; shift 3
  cp "$f" "$STAGE/"; chmod a+r "$STAGE/$(basename "$f")"
  as_pg "$PGBIN/pgbench -n -p $PGPORT -U $PGSUPER -f $STAGE/$(basename "$f") -c $c -j $c -T $t $* $MDB" 2>&1 \
    | awk '/latency average/{lat=$4} /^tps = /{tps=$3} END{printf "%.0f tps, %.3f ms\n", tps, lat}'
}
