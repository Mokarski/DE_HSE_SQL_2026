-- Запрос 1: серверы в стойке RACKSCALE, не прошедшие QA, с дефектами
SELECT hu.serial_number,
       em.model_name,
       r.rack_number,
       qc.total_score,
       qc.is_passed,
       d.description AS defect_description,
       d.severity
FROM hardware_units hu
JOIN equipment_models em ON em.id = hu.model_id
JOIN racks r ON r.id = hu.rack_id
JOIN qa_checks qc ON qc.hardware_id = hu.id
LEFT JOIN defects d ON d.qa_check_id = qc.id
WHERE r.rack_number LIKE 'RACKSCALE%'
  AND qc.is_passed = false
ORDER BY hu.serial_number;
