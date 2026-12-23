\pset pager off
SET client_encoding = 'UTF8';

-- ============================================================
-- data.sql — наполнение базы yadro_fab тестовыми данными
-- Исправленная версия: приведена в соответствие с отчётом.
-- Изменения относительно исходной:
--   1. Стойки переименованы: RACK-01..03 -> RACKSCALE-01..03
--      (условие запросов LIKE 'RACKSCALE%' должно находить строки).
--   2. В QA-проверке 1 сделаны два неуспешных пункта (2 и 3):
--      3 из 5 = 60.00%, is_passed = false (пересчитает триггер).
--   3. Добавлен шестой дефект "Повреждён радиатор охлаждения"
--      к проверке 1 (итого 6 дефектов, VEGMAN R100 — 2 дефекта
--      охлаждения для запроса 4).
-- ============================================================

-- Сотрудники
INSERT INTO employees (full_name, role, department) VALUES
('Иванов Иван',    'инженер', 'Сборка'),
('Петров Пётр',    'инженер', 'Сборка'),
('Сидоров Сидор',  'инженер', 'Сборка'),
('Смирнова Анна',  'QA',      'Контроль качества'),
('Кузнецов Дмитрий','QA',     'Контроль качества');

-- Модели оборудования
INSERT INTO equipment_models (model_name, category) VALUES
('VEGMAN R100',     'Сервер'),
('VEGMAN R200',     'Сервер'),
('KORNFELD D2132',  'Коммутатор'),
('KORNFELD D2150',  'Коммутатор'),
('RACKSCALE R42',   'Стойка');

-- Стойки (имена приведены к виду RACKSCALE-*)
INSERT INTO racks (rack_number, zone, status) VALUES
('RACKSCALE-01', 'A', 'Готова'),
('RACKSCALE-02', 'A', 'Собирается'),
('RACKSCALE-03', 'B', 'На проверке');

-- Оборудование
INSERT INTO hardware_units (serial_number, model_id, rack_id) VALUES
('VEGMAN-R100-0001', 1, 1),
('VEGMAN-R100-0002', 1, 1),
('VEGMAN-R200-0003', 2, 2),
('KORNFELD-D2132-0004', 3, 2),
('KORNFELD-D2150-0005', 4, 2),
('RACKSCALE-R42-0006', 5, NULL);

-- Типы работ
INSERT INTO work_types (work_name) VALUES
('Монтаж'),
('Установка ОС'),
('Настройка сети'),
('Тестирование');

-- Журнал работ (даты относительно текущей даты)
INSERT INTO works_log (hardware_id, employee_id, work_type_id, work_date, duration_minutes) VALUES
(1, 1, 1, CURRENT_DATE - INTERVAL '40 days', 120),
(1, 1, 2, CURRENT_DATE - INTERVAL '35 days', 90),
(2, 2, 1, CURRENT_DATE - INTERVAL '30 days', 100),
(2, 2, 3, CURRENT_DATE - INTERVAL '25 days', 60),
(3, 3, 1, CURRENT_DATE - INTERVAL '20 days', 150),
(3, 3, 2, CURRENT_DATE - INTERVAL '18 days', 80),
(3, 3, 4, CURRENT_DATE - INTERVAL '15 days', 70),
(4, 1, 3, CURRENT_DATE - INTERVAL '10 days', 45),
(5, 2, 1, CURRENT_DATE - INTERVAL '5 days', 60),
(5, 2, 3, CURRENT_DATE - INTERVAL '3 days', 50);

-- Пункты чек-листа
INSERT INTO checklist_items (item_name) VALUES
('Проверка питания'),
('Проверка сети'),
('Температурный режим'),
('Сборка корпуса'),
('Прошивка ПО');

-- QA-проверки
INSERT INTO qa_checks (hardware_id, inspector_id, check_date, total_score, is_passed) VALUES
(1, 4, CURRENT_DATE - INTERVAL '20 days', 0, false),
(2, 4, CURRENT_DATE - INTERVAL '15 days', 0, false),
(3, 5, CURRENT_DATE - INTERVAL '10 days', 0, false),
(4, 5, CURRENT_DATE - INTERVAL '5 days', 0, false),
(5, 4, CURRENT_DATE - INTERVAL '2 days', 0, false);

-- Результаты по пунктам (триггер пересчитает total_score и is_passed)
-- Проверка 1: пункты 2 и 3 неуспешны -> 3/5 = 60%, is_passed = false
INSERT INTO qa_results (qa_check_id, checklist_item_id, is_successful) VALUES
(1, 1, true), (1, 2, false), (1, 3, false), (1, 4, true), (1, 5, true),
(2, 1, true), (2, 2, false), (2, 3, true), (2, 4, true), (2, 5, true),
(3, 1, true), (3, 2, true), (3, 3, true), (3, 4, true), (3, 5, true),
(4, 1, true), (4, 2, true), (4, 3, false), (4, 4, false), (4, 5, true),
(5, 1, true), (5, 2, true), (5, 3, true), (5, 4, true), (5, 5, false);

-- Дефекты (6 штук; к проверке 1 добавлен радиатор — всего
-- у VEGMAN R100 два дефекта охлаждения, как в отчёте)
INSERT INTO defects (qa_check_id, description, severity) VALUES
(1, 'Проблема с системой охлаждения: вентилятор не запускается', 'Критичный'),
(1, 'Повреждён радиатор охлаждения', 'Средний'),
(2, 'Не работает порт сетевой карты', 'Средний'),
(3, 'Незначительные повреждения корпуса', 'Низкий'),
(4, 'Перегрев процессора при нагрузке', 'Критичный'),
(5, 'Не обновлена прошивка', 'Средний');
