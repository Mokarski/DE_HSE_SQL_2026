-- Запрос 7: CTE + оконная функция + JOIN
WITH model_stats AS (
    SELECT em.model_name,
           count(qc.id) AS total_checks,
           count(qc.id) FILTER (WHERE qc.is_passed) AS passed_checks,
           round(avg(qc.total_score), 2) AS avg_score
    FROM equipment_models em
    LEFT JOIN hardware_units hu ON hu.model_id = em.id
    LEFT JOIN qa_checks qc ON qc.hardware_id = hu.id
    GROUP BY em.model_name
)
SELECT model_name,
       total_checks,
       passed_checks,
       avg_score,
       round(100.0 * passed_checks / NULLIF(total_checks, 0), 2) AS pass_rate,
       rank() OVER (ORDER BY avg_score DESC NULLS LAST) AS rank_by_score
FROM model_stats
ORDER BY rank_by_score;
