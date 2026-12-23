-- Запрос 6: оборудование с числом дефектов выше среднего (подзапрос)
SELECT hu.serial_number,
       em.model_name,
       (SELECT count(*) FROM defects d
        JOIN qa_checks qc ON qc.id = d.qa_check_id
        WHERE qc.hardware_id = hu.id) AS defects_cnt
FROM hardware_units hu
JOIN equipment_models em ON em.id = hu.model_id
WHERE (SELECT count(*) FROM defects d
       JOIN qa_checks qc ON qc.id = d.qa_check_id
       WHERE qc.hardware_id = hu.id)
      > (SELECT avg(cnt) FROM (
            SELECT count(*) AS cnt
            FROM defects d
            JOIN qa_checks qc ON qc.id = d.qa_check_id
            GROUP BY qc.hardware_id
         ) AS avg_defects)
ORDER BY defects_cnt DESC;
