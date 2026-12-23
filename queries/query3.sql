-- Запрос 3: коммутаторы KORNFELD без настройки сети в текущем месяце
SELECT hu.serial_number,
       em.model_name
FROM hardware_units hu
JOIN equipment_models em ON em.id = hu.model_id
WHERE em.category = 'Коммутатор'
  AND em.model_name LIKE 'KORNFELD%'
  AND NOT EXISTS (
      SELECT 1
      FROM works_log w
      JOIN work_types wt ON wt.id = w.work_type_id
      WHERE w.hardware_id = hu.id
        AND wt.work_name = 'Настройка сети'
        AND date_trunc('month', w.work_date) = date_trunc('month', CURRENT_DATE)
  )
ORDER BY hu.serial_number;
