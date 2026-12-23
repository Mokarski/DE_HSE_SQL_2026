#!/usr/bin/env bash
# ============================================================
# pg_backup_info.sh — список баз, список таблиц и их дампы
# Запуск:  sudo bash pg_backup_info.sh [каталог_вывода]
# ============================================================
set -euo pipefail

STAMP=$(date +%Y-%m-%d_%H%M%S)
OUTDIR="${1:-/tmp/pg_backup_$STAMP}"
mkdir -p "$OUTDIR"

# helper: команды psql/pg_dump выполняются от postgres,
# а перенаправления в файлы делает текущий shell — файлы создаются
# от имени запустившего пользователя, права на каталог не нужны postgres'у
as_pg() {
if [[ "$(id -un)" == "postgres" ]]; then
  "$@"
else
  su postgres -s /bin/bash -c "$(printf '%q ' "$@")"
fi
}

PSQL="psql -X -At -q -U postgres"    # -At: без заголовков, tab-разделитель

# 1. Список баз данных (без системных шаблонных)
as_pg $PSQL -c "SELECT datname FROM pg_database
        WHERE datallowconn AND NOT datistemplate ORDER BY 1" \
> "$OUTDIR/databases.lst"

# 2. По каждой базе: список таблиц, полный дамп, отдельные дампы таблиц
while IFS= read -r db; do
echo "База: $db" >> "$OUTDIR/summary.txt"

# 2.1 Таблицы: имя, примерное число строк, размер (с индексами и TOAST)
as_pg $PSQL -d "$db" -c "
    SELECT c.relname,
           c.reltuples::bigint AS approx_rows,
           pg_size_pretty(pg_total_relation_size(c.oid)) AS size
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname NOT IN ('pg_catalog','information_schema','pg_toast')
      AND c.relkind = 'r'
    ORDER BY 1" >> "$OUTDIR/summary.txt"

# 2.2 Полный дамп базы (схема + данные)
as_pg pg_dump -d "$db" > "$OUTDIR/${db}_full.sql"

# 2.3 Дамп каждой таблицы отдельно (схема + данные)
while IFS= read -r tbl; do
    as_pg pg_dump -d "$db" -t "$tbl" > "$OUTDIR/${db}__${tbl##*.}.sql"
done < <(as_pg $PSQL -d "$db" -c "
    SELECT n.nspname || '.' || c.relname
    FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname NOT IN ('pg_catalog','information_schema','pg_toast')
      AND c.relkind = 'r' ORDER BY 1")
done < "$OUTDIR/databases.lst"

# 3. Глобальные объекты (роли, табличные пространства) — на всякий случай
as_pg pg_dumpall --globals-only > "$OUTDIR/globals.sql"

echo "Готово. Результаты: $OUTDIR"
ls -lh "$OUTDIR"

