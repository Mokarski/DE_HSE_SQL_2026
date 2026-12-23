-- Запрос 5: рейтинг инженеров по успешным стойкам за квартал (оконная функция)
WITH quarter_works AS (
    SELECT w.employee_id,
           count(DISTINCT hu.rack_id) AS racks_cnt
    FROM works_log w
    JOIN hardware_units hu ON hu.id = w.hardware_id
    WHERE w.work_date >= date_trunc('quarter', CURRENT_DATE)
      AND hu.rack_id IS NOT NULL
    GROUP BY w.employee_id
)
SELECT e.full_name,
       qw.racks_cnt,
       rank() OVER (ORDER BY qw.racks_cnt DESC) AS rank_position
FROM quarter_works qw
JOIN employees e ON e.id = qw.employee_id
WHERE e.role = 'инженер'
ORDER BY rank_position;
