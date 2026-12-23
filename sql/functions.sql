\pset pager off
SET client_encoding = 'UTF8';

-- ============================================================
-- Триггерная функция 1: пересчёт total_score и is_passed
-- при изменении qa_results
-- ============================================================
CREATE OR REPLACE FUNCTION fn_qa_recalc_score() RETURNS trigger AS $$
DECLARE
    v_qa_check_id integer;
    v_total_items integer;
    v_success_cnt integer;
    v_percent     numeric(5,2);
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_qa_check_id := OLD.qa_check_id;
    ELSE
        v_qa_check_id := NEW.qa_check_id;
    END IF;

    SELECT count(*) INTO v_total_items
    FROM qa_results
    WHERE qa_check_id = v_qa_check_id;

    SELECT count(*) INTO v_success_cnt
    FROM qa_results
    WHERE qa_check_id = v_qa_check_id
      AND is_successful = true;

    IF v_total_items = 0 THEN
        v_percent := 0;
    ELSE
        v_percent := round((v_success_cnt::numeric / v_total_items) * 100, 2);
    END IF;

    UPDATE qa_checks
    SET total_score = v_percent,
        is_passed   = (v_percent >= 80)
    WHERE id = v_qa_check_id;

    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_qa_recalc_score ON qa_results;
CREATE TRIGGER trg_qa_recalc_score
AFTER INSERT OR UPDATE OR DELETE ON qa_results
FOR EACH ROW EXECUTE FUNCTION fn_qa_recalc_score();

-- ============================================================
-- Триггерная функция 2: автоматическая проверка серийного номера
-- при вставке hardware_units
-- ============================================================
CREATE OR REPLACE FUNCTION fn_check_serial_format() RETURNS trigger AS $$
DECLARE
    v_category text;
BEGIN
    SELECT category INTO v_category
    FROM equipment_models
    WHERE id = NEW.model_id;

    IF v_category = 'Сервер' AND NEW.serial_number !~ '^VEGMAN-' THEN
        RAISE EXCEPTION 'Серийный номер сервера должен начинаться с VEGMAN-';
    ELSIF v_category = 'Коммутатор' AND NEW.serial_number !~ '^KORNFELD-' THEN
        RAISE EXCEPTION 'Серийный номер коммутатора должен начинаться с KORNFELD-';
    ELSIF v_category = 'Стойка' AND NEW.serial_number !~ '^RACKSCALE-' THEN
        RAISE EXCEPTION 'Серийный номер стойки должен начинаться с RACKSCALE-';
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_check_serial_format ON hardware_units;
CREATE TRIGGER trg_check_serial_format
BEFORE INSERT OR UPDATE OF serial_number, model_id ON hardware_units
FOR EACH ROW EXECUTE FUNCTION fn_check_serial_format();

-- ============================================================
-- Хранимая функция 1: нагрузка инженеров за период
-- ============================================================
CREATE OR REPLACE FUNCTION fn_engineer_workload(p_start date, p_end date)
RETURNS TABLE(
    employee_name text,
    works_count   bigint,
    total_minutes bigint,
    avg_minutes   numeric
) AS $$
BEGIN
    RETURN QUERY
    SELECT e.full_name,
           count(w.id) AS works_count,
           coalesce(sum(w.duration_minutes), 0) AS total_minutes,
           round(coalesce(avg(w.duration_minutes), 0), 2) AS avg_minutes
    FROM employees e
    LEFT JOIN works_log w ON w.employee_id = e.id
        AND w.work_date::date BETWEEN p_start AND p_end
    WHERE e.role = 'инженер'
    GROUP BY e.full_name
    ORDER BY works_count DESC, employee_name;
END;
$$ LANGUAGE plpgsql;

-- ============================================================
-- Хранимая функция 2: доля брака по моделям оборудования
-- ============================================================
CREATE OR REPLACE FUNCTION fn_model_defect_rate()
RETURNS TABLE(
    model_name    text,
    total_checks  bigint,
    failed_checks bigint,
    defect_rate   numeric
) AS $$
BEGIN
    RETURN QUERY
    SELECT em.model_name,
           count(qc.id) AS total_checks,
           count(qc.id) FILTER (WHERE qc.is_passed = false) AS failed_checks,
           round(
               (count(qc.id) FILTER (WHERE qc.is_passed = false)::numeric
                / nullif(count(qc.id), 0)) * 100,
               2
           ) AS defect_rate
    FROM equipment_models em
    LEFT JOIN hardware_units hu ON hu.model_id = em.id
    LEFT JOIN qa_checks qc ON qc.hardware_id = hu.id
    GROUP BY em.model_name
    ORDER BY defect_rate DESC NULLS LAST;
END;
$$ LANGUAGE plpgsql;
