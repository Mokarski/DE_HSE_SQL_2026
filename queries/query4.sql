-- Запрос 4: модель VEGMAN, чаще всего возвращавшаяся из-за охлаждения
SELECT em.model_name,
       count(d.id) AS cooling_defects_cnt
FROM defects d
JOIN qa_checks qc ON qc.id = d.qa_check_id
JOIN hardware_units hu ON hu.id = qc.hardware_id
JOIN equipment_models em ON em.id = hu.model_id
WHERE em.model_name LIKE 'VEGMAN%'
  AND d.description ILIKE '%охлажд%'
GROUP BY em.model_name
ORDER BY cooling_defects_cnt DESC
LIMIT 1;
