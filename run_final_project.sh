#!/bin/bash
set -u

BASE="/tmp/yadro_project"
OUT="/root/final_project_output.txt"

mkdir -p "$BASE"
exec > >(tee "$OUT") 2>&1

echo "============================================================"
echo "ФИНАЛЬНЫЙ ПРОЕКТ YADRO FAB DUBNA. Запуск: $(date)"
echo "============================================================"

# ------------------------------------------------------------------
# 1. Создание базы данных
# ------------------------------------------------------------------
echo "--- Создание БД yadro_fab ---"
su postgres -c "dropdb --if-exists yadro_fab"
su postgres -c "createdb yadro_fab"

echo "--- Выполнение schema.sql ---"
su postgres -c "PGCLIENTENCODING=UTF8 psql -X -v ON_ERROR_STOP=1 -d yadro_fab -f '$BASE/schema.sql'"

echo "--- Выполнение functions.sql ---"
su postgres -c "PGCLIENTENCODING=UTF8 psql -X -v ON_ERROR_STOP=1 -d yadro_fab -f '$BASE/functions.sql'"

echo "--- Выполнение data.sql ---"
su postgres -c "PGCLIENTENCODING=UTF8 psql -X -v ON_ERROR_STOP=1 -d yadro_fab -f '$BASE/data.sql'"

echo "--- Проверка триггеров: вставка некорректного серийного номера ---"
su postgres -c "PGCLIENTENCODING=UTF8 psql -X -d yadro_fab -c \"INSERT INTO hardware_units (serial_number, model_id, rack_id) VALUES ('WRONG-0001', 1, 1);\"" 2>&1 || true

echo "--- Вызов хранимых функций ---"
su postgres -c "PGCLIENTENCODING=UTF8 psql -X -d yadro_fab -c \"SELECT * FROM fn_engineer_workload((CURRENT_DATE - INTERVAL '60 days')::date, CURRENT_DATE);\""
su postgres -c "PGCLIENTENCODING=UTF8 psql -X -d yadro_fab -c \"SELECT * FROM fn_model_defect_rate();\""

echo "--- Выполнение запросов ---"
for q in query1 query2 query3 query4 query5 query6 query7; do
    echo ""
    echo "==================== $q.sql ===================="
    su postgres -c "PGCLIENTENCODING=UTF8 psql -X -d yadro_fab -f '$BASE/$q.sql'"
done

echo "--- Резервная копия pg_dump ---"
su postgres -c "pg_dump -d yadro_fab -f '$BASE/yadro_fab_backup.sql'"
ls -l "$BASE/yadro_fab_backup.sql"
echo "Дамп сохранён в $BASE/yadro_fab_backup.sql"

echo "============================================================"
echo "ГОТОВО. Полный вывод сохранён в $OUT"
echo "Показать: cat $OUT"
echo "============================================================"
