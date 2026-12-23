\pset pager off
SET client_encoding = 'UTF8';

-- ============================================================
-- Таблица employees (Сотрудники)
-- ============================================================
CREATE TABLE employees (
    id          serial PRIMARY KEY,
    full_name   text NOT NULL,
    role        text NOT NULL CHECK (role IN ('инженер', 'QA')),
    department  text NOT NULL DEFAULT 'Производство'
);
COMMENT ON TABLE employees IS 'Сотрудники производственной площадки';
COMMENT ON COLUMN employees.role IS 'Роль: инженер или QA';

-- ============================================================
-- Таблица equipment_models (Модели оборудования)
-- ============================================================
CREATE TABLE equipment_models (
    id          serial PRIMARY KEY,
    model_name  text NOT NULL UNIQUE,
    category    text NOT NULL CHECK (category IN ('Сервер', 'Коммутатор', 'Стойка'))
);
COMMENT ON TABLE equipment_models IS 'Справочник моделей оборудования (VEGMAN, KORNFELD, RACKSCALE)';

-- ============================================================
-- Таблица racks (Стойки)
-- ============================================================
CREATE TABLE racks (
    id          serial PRIMARY KEY,
    rack_number text NOT NULL UNIQUE,
    zone        text NOT NULL,
    status      text NOT NULL CHECK (status IN ('Собирается', 'Готова', 'На проверке'))
);
COMMENT ON TABLE racks IS 'Серверные стойки RACKSCALE';

-- ============================================================
-- Таблица hardware_units (Единицы оборудования)
-- ============================================================
CREATE TABLE hardware_units (
    id             serial PRIMARY KEY,
    serial_number  text NOT NULL UNIQUE,
    model_id       integer NOT NULL REFERENCES equipment_models(id) ON UPDATE CASCADE,
    rack_id        integer REFERENCES racks(id) ON UPDATE CASCADE
);
COMMENT ON TABLE hardware_units IS 'Конкретные экземпляры оборудования с серийными номерами';

-- ============================================================
-- Таблица work_types (Типы работ)
-- ============================================================
CREATE TABLE work_types (
    id         serial PRIMARY KEY,
    work_name  text NOT NULL UNIQUE
);
COMMENT ON TABLE work_types IS 'Справочник типов работ (монтаж, установка ОС, настройка сети, тестирование)';

-- ============================================================
-- Таблица works_log (Журнал работ)
-- ============================================================
CREATE TABLE works_log (
    id               serial PRIMARY KEY,
    hardware_id      integer NOT NULL REFERENCES hardware_units(id) ON UPDATE CASCADE,
    employee_id      integer NOT NULL REFERENCES employees(id) ON UPDATE CASCADE,
    work_type_id     integer NOT NULL REFERENCES work_types(id) ON UPDATE CASCADE,
    work_date        timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    duration_minutes integer NOT NULL CHECK (duration_minutes > 0)
);
COMMENT ON TABLE works_log IS 'Журнал выполненных работ: кто, когда и что делал';

CREATE INDEX idx_works_log_hardware ON works_log(hardware_id);
CREATE INDEX idx_works_log_employee ON works_log(employee_id);
CREATE INDEX idx_works_log_date ON works_log(work_date);

-- ============================================================
-- Таблица qa_checks (Проверки QA)
-- ============================================================
CREATE TABLE qa_checks (
    id           serial PRIMARY KEY,
    hardware_id  integer NOT NULL REFERENCES hardware_units(id) ON UPDATE CASCADE,
    inspector_id integer NOT NULL REFERENCES employees(id) ON UPDATE CASCADE,
    check_date   timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_score  numeric(5,2) NOT NULL DEFAULT 0,
    is_passed    boolean NOT NULL DEFAULT false
);
COMMENT ON TABLE qa_checks IS 'Проверки качества (QA) оборудования';

CREATE INDEX idx_qa_checks_hardware ON qa_checks(hardware_id);

-- ============================================================
-- Таблица checklist_items (Пункты чек-листа)
-- ============================================================
CREATE TABLE checklist_items (
    id         serial PRIMARY KEY,
    item_name  text NOT NULL UNIQUE
);
COMMENT ON TABLE checklist_items IS 'Пункты чек-листа QA (питание, сеть, температура и т.д.)';

-- ============================================================
-- Таблица qa_results (Результаты по пунктам чек-листа)
-- ============================================================
CREATE TABLE qa_results (
    id                serial PRIMARY KEY,
    qa_check_id       integer NOT NULL REFERENCES qa_checks(id) ON DELETE CASCADE,
    checklist_item_id integer NOT NULL REFERENCES checklist_items(id) ON UPDATE CASCADE,
    is_successful     boolean NOT NULL DEFAULT false,
    UNIQUE (qa_check_id, checklist_item_id)
);
COMMENT ON TABLE qa_results IS 'Результаты проверки по каждому пункту чек-листа';

-- ============================================================
-- Таблица defects (Дефекты)
-- ============================================================
CREATE TABLE defects (
    id           serial PRIMARY KEY,
    qa_check_id  integer NOT NULL REFERENCES qa_checks(id) ON DELETE CASCADE,
    description  text NOT NULL,
    severity     text NOT NULL CHECK (severity IN ('Критичный', 'Средний', 'Низкий'))
);
COMMENT ON TABLE defects IS 'Выявленные дефекты в ходе QA-проверки';

-- ============================================================
-- Представление для удобного просмотра оборудования
-- ============================================================
CREATE VIEW v_hardware_full AS
SELECT hu.id,
       hu.serial_number,
       em.model_name,
       em.category,
       r.rack_number,
       r.zone,
       r.status AS rack_status
FROM hardware_units hu
JOIN equipment_models em ON em.id = hu.model_id
LEFT JOIN racks r ON r.id = hu.rack_id;

COMMENT ON VIEW v_hardware_full IS 'Оборудование с моделью и стойкой';
