-- Запрос 2: средний балл QA по инженерам за последний месяц
SELECT e.full_name,
       round(avg(qc.total_score), 2) AS avg_qa_score,
       count(qc.id) AS checks_cnt
FROM employees e
JOIN works_log w ON w.employee_id = e.id
JOIN qa_checks qc ON qc.hardware_id = w.hardware_id
WHERE e.role = 'инженер'
  AND w.work_date >= CURRENT_DATE - INTERVAL '1 month'
GROUP BY e.full_name
ORDER BY avg_qa_score DESC;
