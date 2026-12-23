--
-- PostgreSQL database dump
--

-- Dumped from database version 17beta3
-- Dumped by pg_dump version 17beta3

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: fn_check_serial_format(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.fn_check_serial_format() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION public.fn_check_serial_format() OWNER TO postgres;

--
-- Name: fn_engineer_workload(date, date); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.fn_engineer_workload(p_start date, p_end date) RETURNS TABLE(employee_name text, works_count bigint, total_minutes bigint, avg_minutes numeric)
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION public.fn_engineer_workload(p_start date, p_end date) OWNER TO postgres;

--
-- Name: fn_model_defect_rate(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.fn_model_defect_rate() RETURNS TABLE(model_name text, total_checks bigint, failed_checks bigint, defect_rate numeric)
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION public.fn_model_defect_rate() OWNER TO postgres;

--
-- Name: fn_qa_recalc_score(); Type: FUNCTION; Schema: public; Owner: postgres
--

CREATE FUNCTION public.fn_qa_recalc_score() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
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
$$;


ALTER FUNCTION public.fn_qa_recalc_score() OWNER TO postgres;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: checklist_items; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.checklist_items (
    id integer NOT NULL,
    item_name text NOT NULL
);


ALTER TABLE public.checklist_items OWNER TO postgres;

--
-- Name: TABLE checklist_items; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.checklist_items IS 'Пункты чек-листа QA (питание, сеть, температура и т.д.)';


--
-- Name: checklist_items_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.checklist_items_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.checklist_items_id_seq OWNER TO postgres;

--
-- Name: checklist_items_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.checklist_items_id_seq OWNED BY public.checklist_items.id;


--
-- Name: defects; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.defects (
    id integer NOT NULL,
    qa_check_id integer NOT NULL,
    description text NOT NULL,
    severity text NOT NULL,
    CONSTRAINT defects_severity_check CHECK ((severity = ANY (ARRAY['Критичный'::text, 'Средний'::text, 'Низкий'::text])))
);


ALTER TABLE public.defects OWNER TO postgres;

--
-- Name: TABLE defects; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.defects IS 'Выявленные дефекты в ходе QA-проверки';


--
-- Name: defects_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.defects_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.defects_id_seq OWNER TO postgres;

--
-- Name: defects_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.defects_id_seq OWNED BY public.defects.id;


--
-- Name: employees; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.employees (
    id integer NOT NULL,
    full_name text NOT NULL,
    role text NOT NULL,
    department text DEFAULT 'Производство'::text NOT NULL,
    CONSTRAINT employees_role_check CHECK ((role = ANY (ARRAY['инженер'::text, 'QA'::text])))
);


ALTER TABLE public.employees OWNER TO postgres;

--
-- Name: TABLE employees; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.employees IS 'Сотрудники производственной площадки';


--
-- Name: COLUMN employees.role; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON COLUMN public.employees.role IS 'Роль: инженер или QA';


--
-- Name: employees_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.employees_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.employees_id_seq OWNER TO postgres;

--
-- Name: employees_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.employees_id_seq OWNED BY public.employees.id;


--
-- Name: equipment_models; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.equipment_models (
    id integer NOT NULL,
    model_name text NOT NULL,
    category text NOT NULL,
    CONSTRAINT equipment_models_category_check CHECK ((category = ANY (ARRAY['Сервер'::text, 'Коммутатор'::text, 'Стойка'::text])))
);


ALTER TABLE public.equipment_models OWNER TO postgres;

--
-- Name: TABLE equipment_models; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.equipment_models IS 'Справочник моделей оборудования (VEGMAN, KORNFELD, RACKSCALE)';


--
-- Name: equipment_models_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.equipment_models_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.equipment_models_id_seq OWNER TO postgres;

--
-- Name: equipment_models_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.equipment_models_id_seq OWNED BY public.equipment_models.id;


--
-- Name: hardware_units; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.hardware_units (
    id integer NOT NULL,
    serial_number text NOT NULL,
    model_id integer NOT NULL,
    rack_id integer
);


ALTER TABLE public.hardware_units OWNER TO postgres;

--
-- Name: TABLE hardware_units; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.hardware_units IS 'Конкретные экземпляры оборудования с серийными номерами';


--
-- Name: hardware_units_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.hardware_units_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.hardware_units_id_seq OWNER TO postgres;

--
-- Name: hardware_units_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.hardware_units_id_seq OWNED BY public.hardware_units.id;


--
-- Name: qa_checks; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.qa_checks (
    id integer NOT NULL,
    hardware_id integer NOT NULL,
    inspector_id integer NOT NULL,
    check_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    total_score numeric(5,2) DEFAULT 0 NOT NULL,
    is_passed boolean DEFAULT false NOT NULL
);


ALTER TABLE public.qa_checks OWNER TO postgres;

--
-- Name: TABLE qa_checks; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.qa_checks IS 'Проверки качества (QA) оборудования';


--
-- Name: qa_checks_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.qa_checks_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.qa_checks_id_seq OWNER TO postgres;

--
-- Name: qa_checks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.qa_checks_id_seq OWNED BY public.qa_checks.id;


--
-- Name: qa_results; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.qa_results (
    id integer NOT NULL,
    qa_check_id integer NOT NULL,
    checklist_item_id integer NOT NULL,
    is_successful boolean DEFAULT false NOT NULL
);


ALTER TABLE public.qa_results OWNER TO postgres;

--
-- Name: TABLE qa_results; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.qa_results IS 'Результаты проверки по каждому пункту чек-листа';


--
-- Name: qa_results_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.qa_results_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.qa_results_id_seq OWNER TO postgres;

--
-- Name: qa_results_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.qa_results_id_seq OWNED BY public.qa_results.id;


--
-- Name: racks; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.racks (
    id integer NOT NULL,
    rack_number text NOT NULL,
    zone text NOT NULL,
    status text NOT NULL,
    CONSTRAINT racks_status_check CHECK ((status = ANY (ARRAY['Собирается'::text, 'Готова'::text, 'На проверке'::text])))
);


ALTER TABLE public.racks OWNER TO postgres;

--
-- Name: TABLE racks; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.racks IS 'Серверные стойки RACKSCALE';


--
-- Name: racks_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.racks_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.racks_id_seq OWNER TO postgres;

--
-- Name: racks_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.racks_id_seq OWNED BY public.racks.id;


--
-- Name: v_hardware_full; Type: VIEW; Schema: public; Owner: postgres
--

CREATE VIEW public.v_hardware_full AS
 SELECT hu.id,
    hu.serial_number,
    em.model_name,
    em.category,
    r.rack_number,
    r.zone,
    r.status AS rack_status
   FROM ((public.hardware_units hu
     JOIN public.equipment_models em ON ((em.id = hu.model_id)))
     LEFT JOIN public.racks r ON ((r.id = hu.rack_id)));


ALTER VIEW public.v_hardware_full OWNER TO postgres;

--
-- Name: VIEW v_hardware_full; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON VIEW public.v_hardware_full IS 'Оборудование с моделью и стойкой';


--
-- Name: work_types; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.work_types (
    id integer NOT NULL,
    work_name text NOT NULL
);


ALTER TABLE public.work_types OWNER TO postgres;

--
-- Name: TABLE work_types; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.work_types IS 'Справочник типов работ (монтаж, установка ОС, настройка сети, тестирование)';


--
-- Name: work_types_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.work_types_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.work_types_id_seq OWNER TO postgres;

--
-- Name: work_types_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.work_types_id_seq OWNED BY public.work_types.id;


--
-- Name: works_log; Type: TABLE; Schema: public; Owner: postgres
--

CREATE TABLE public.works_log (
    id integer NOT NULL,
    hardware_id integer NOT NULL,
    employee_id integer NOT NULL,
    work_type_id integer NOT NULL,
    work_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL,
    duration_minutes integer NOT NULL,
    CONSTRAINT works_log_duration_minutes_check CHECK ((duration_minutes > 0))
);


ALTER TABLE public.works_log OWNER TO postgres;

--
-- Name: TABLE works_log; Type: COMMENT; Schema: public; Owner: postgres
--

COMMENT ON TABLE public.works_log IS 'Журнал выполненных работ: кто, когда и что делал';


--
-- Name: works_log_id_seq; Type: SEQUENCE; Schema: public; Owner: postgres
--

CREATE SEQUENCE public.works_log_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.works_log_id_seq OWNER TO postgres;

--
-- Name: works_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: postgres
--

ALTER SEQUENCE public.works_log_id_seq OWNED BY public.works_log.id;


--
-- Name: checklist_items id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.checklist_items ALTER COLUMN id SET DEFAULT nextval('public.checklist_items_id_seq'::regclass);


--
-- Name: defects id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.defects ALTER COLUMN id SET DEFAULT nextval('public.defects_id_seq'::regclass);


--
-- Name: employees id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees ALTER COLUMN id SET DEFAULT nextval('public.employees_id_seq'::regclass);


--
-- Name: equipment_models id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_models ALTER COLUMN id SET DEFAULT nextval('public.equipment_models_id_seq'::regclass);


--
-- Name: hardware_units id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.hardware_units ALTER COLUMN id SET DEFAULT nextval('public.hardware_units_id_seq'::regclass);


--
-- Name: qa_checks id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_checks ALTER COLUMN id SET DEFAULT nextval('public.qa_checks_id_seq'::regclass);


--
-- Name: qa_results id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_results ALTER COLUMN id SET DEFAULT nextval('public.qa_results_id_seq'::regclass);


--
-- Name: racks id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.racks ALTER COLUMN id SET DEFAULT nextval('public.racks_id_seq'::regclass);


--
-- Name: work_types id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.work_types ALTER COLUMN id SET DEFAULT nextval('public.work_types_id_seq'::regclass);


--
-- Name: works_log id; Type: DEFAULT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.works_log ALTER COLUMN id SET DEFAULT nextval('public.works_log_id_seq'::regclass);


--
-- Data for Name: checklist_items; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.checklist_items (id, item_name) FROM stdin;
1	Проверка питания
2	Проверка сети
3	Температурный режим
4	Сборка корпуса
5	Прошивка ПО
\.


--
-- Data for Name: defects; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.defects (id, qa_check_id, description, severity) FROM stdin;
1	1	Проблема с системой охлаждения: вентилятор не запускается	Критичный
2	1	Повреждён радиатор охлаждения	Средний
3	2	Не работает порт сетевой карты	Средний
4	3	Незначительные повреждения корпуса	Низкий
5	4	Перегрев процессора при нагрузке	Критичный
6	5	Не обновлена прошивка	Средний
\.


--
-- Data for Name: employees; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.employees (id, full_name, role, department) FROM stdin;
1	Иванов Иван	инженер	Сборка
2	Петров Пётр	инженер	Сборка
3	Сидоров Сидор	инженер	Сборка
4	Смирнова Анна	QA	Контроль качества
5	Кузнецов Дмитрий	QA	Контроль качества
\.


--
-- Data for Name: equipment_models; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.equipment_models (id, model_name, category) FROM stdin;
1	VEGMAN R100	Сервер
2	VEGMAN R200	Сервер
3	KORNFELD D2132	Коммутатор
4	KORNFELD D2150	Коммутатор
5	RACKSCALE R42	Стойка
\.


--
-- Data for Name: hardware_units; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.hardware_units (id, serial_number, model_id, rack_id) FROM stdin;
1	VEGMAN-R100-0001	1	1
2	VEGMAN-R100-0002	1	1
3	VEGMAN-R200-0003	2	2
4	KORNFELD-D2132-0004	3	2
5	KORNFELD-D2150-0005	4	2
6	RACKSCALE-R42-0006	5	\N
\.


--
-- Data for Name: qa_checks; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.qa_checks (id, hardware_id, inspector_id, check_date, total_score, is_passed) FROM stdin;
1	1	4	2026-12-01 00:00:00	60.00	f
2	2	4	2026-12-06 00:00:00	80.00	t
3	3	5	2026-12-11 00:00:00	100.00	t
4	4	5	2026-12-16 00:00:00	60.00	f
5	5	4	2026-12-19 00:00:00	80.00	t
\.


--
-- Data for Name: qa_results; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.qa_results (id, qa_check_id, checklist_item_id, is_successful) FROM stdin;
1	1	1	t
2	1	2	t
3	1	3	f
4	1	4	f
5	1	5	t
6	2	1	t
7	2	2	f
8	2	3	t
9	2	4	t
10	2	5	t
11	3	1	t
12	3	2	t
13	3	3	t
14	3	4	t
15	3	5	t
16	4	1	t
17	4	2	t
18	4	3	f
19	4	4	f
20	4	5	t
21	5	1	t
22	5	2	t
23	5	3	t
24	5	4	t
25	5	5	f
\.


--
-- Data for Name: racks; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.racks (id, rack_number, zone, status) FROM stdin;
1	RACKSCALE-01	A	Готова
2	RACKSCALE-02	A	Собирается
3	RACKSCALE-03	B	На проверке
\.


--
-- Data for Name: work_types; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.work_types (id, work_name) FROM stdin;
1	Монтаж
2	Установка ОС
3	Настройка сети
4	Тестирование
\.


--
-- Data for Name: works_log; Type: TABLE DATA; Schema: public; Owner: postgres
--

COPY public.works_log (id, hardware_id, employee_id, work_type_id, work_date, duration_minutes) FROM stdin;
1	1	1	1	2026-11-11 00:00:00	120
2	1	1	2	2026-11-16 00:00:00	90
3	2	2	1	2026-11-21 00:00:00	100
4	2	2	3	2026-11-26 00:00:00	60
5	3	3	1	2026-12-01 00:00:00	150
6	3	3	2	2026-12-03 00:00:00	80
7	3	3	4	2026-12-06 00:00:00	70
8	4	1	3	2026-11-06 00:00:00	45
9	5	2	1	2026-12-16 00:00:00	60
10	5	2	3	2026-11-06 00:00:00	50
\.


--
-- Name: checklist_items_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.checklist_items_id_seq', 5, true);


--
-- Name: defects_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.defects_id_seq', 6, true);


--
-- Name: employees_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.employees_id_seq', 5, true);


--
-- Name: equipment_models_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.equipment_models_id_seq', 5, true);


--
-- Name: hardware_units_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.hardware_units_id_seq', 7, true);


--
-- Name: qa_checks_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.qa_checks_id_seq', 5, true);


--
-- Name: qa_results_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.qa_results_id_seq', 25, true);


--
-- Name: racks_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.racks_id_seq', 3, true);


--
-- Name: work_types_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.work_types_id_seq', 4, true);


--
-- Name: works_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: postgres
--

SELECT pg_catalog.setval('public.works_log_id_seq', 10, true);


--
-- Name: checklist_items checklist_items_item_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.checklist_items
    ADD CONSTRAINT checklist_items_item_name_key UNIQUE (item_name);


--
-- Name: checklist_items checklist_items_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.checklist_items
    ADD CONSTRAINT checklist_items_pkey PRIMARY KEY (id);


--
-- Name: defects defects_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.defects
    ADD CONSTRAINT defects_pkey PRIMARY KEY (id);


--
-- Name: employees employees_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.employees
    ADD CONSTRAINT employees_pkey PRIMARY KEY (id);


--
-- Name: equipment_models equipment_models_model_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_models
    ADD CONSTRAINT equipment_models_model_name_key UNIQUE (model_name);


--
-- Name: equipment_models equipment_models_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.equipment_models
    ADD CONSTRAINT equipment_models_pkey PRIMARY KEY (id);


--
-- Name: hardware_units hardware_units_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.hardware_units
    ADD CONSTRAINT hardware_units_pkey PRIMARY KEY (id);


--
-- Name: hardware_units hardware_units_serial_number_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.hardware_units
    ADD CONSTRAINT hardware_units_serial_number_key UNIQUE (serial_number);


--
-- Name: qa_checks qa_checks_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_checks
    ADD CONSTRAINT qa_checks_pkey PRIMARY KEY (id);


--
-- Name: qa_results qa_results_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_results
    ADD CONSTRAINT qa_results_pkey PRIMARY KEY (id);


--
-- Name: qa_results qa_results_qa_check_id_checklist_item_id_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_results
    ADD CONSTRAINT qa_results_qa_check_id_checklist_item_id_key UNIQUE (qa_check_id, checklist_item_id);


--
-- Name: racks racks_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.racks
    ADD CONSTRAINT racks_pkey PRIMARY KEY (id);


--
-- Name: racks racks_rack_number_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.racks
    ADD CONSTRAINT racks_rack_number_key UNIQUE (rack_number);


--
-- Name: work_types work_types_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.work_types
    ADD CONSTRAINT work_types_pkey PRIMARY KEY (id);


--
-- Name: work_types work_types_work_name_key; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.work_types
    ADD CONSTRAINT work_types_work_name_key UNIQUE (work_name);


--
-- Name: works_log works_log_pkey; Type: CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.works_log
    ADD CONSTRAINT works_log_pkey PRIMARY KEY (id);


--
-- Name: idx_qa_checks_hardware; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_qa_checks_hardware ON public.qa_checks USING btree (hardware_id);


--
-- Name: idx_works_log_date; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_works_log_date ON public.works_log USING btree (work_date);


--
-- Name: idx_works_log_employee; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_works_log_employee ON public.works_log USING btree (employee_id);


--
-- Name: idx_works_log_hardware; Type: INDEX; Schema: public; Owner: postgres
--

CREATE INDEX idx_works_log_hardware ON public.works_log USING btree (hardware_id);


--
-- Name: hardware_units trg_check_serial_format; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_check_serial_format BEFORE INSERT OR UPDATE OF serial_number, model_id ON public.hardware_units FOR EACH ROW EXECUTE FUNCTION public.fn_check_serial_format();


--
-- Name: qa_results trg_qa_recalc_score; Type: TRIGGER; Schema: public; Owner: postgres
--

CREATE TRIGGER trg_qa_recalc_score AFTER INSERT OR DELETE OR UPDATE ON public.qa_results FOR EACH ROW EXECUTE FUNCTION public.fn_qa_recalc_score();


--
-- Name: defects defects_qa_check_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.defects
    ADD CONSTRAINT defects_qa_check_id_fkey FOREIGN KEY (qa_check_id) REFERENCES public.qa_checks(id) ON DELETE CASCADE;


--
-- Name: hardware_units hardware_units_model_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.hardware_units
    ADD CONSTRAINT hardware_units_model_id_fkey FOREIGN KEY (model_id) REFERENCES public.equipment_models(id) ON UPDATE CASCADE;


--
-- Name: hardware_units hardware_units_rack_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.hardware_units
    ADD CONSTRAINT hardware_units_rack_id_fkey FOREIGN KEY (rack_id) REFERENCES public.racks(id) ON UPDATE CASCADE;


--
-- Name: qa_checks qa_checks_hardware_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_checks
    ADD CONSTRAINT qa_checks_hardware_id_fkey FOREIGN KEY (hardware_id) REFERENCES public.hardware_units(id) ON UPDATE CASCADE;


--
-- Name: qa_checks qa_checks_inspector_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_checks
    ADD CONSTRAINT qa_checks_inspector_id_fkey FOREIGN KEY (inspector_id) REFERENCES public.employees(id) ON UPDATE CASCADE;


--
-- Name: qa_results qa_results_checklist_item_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_results
    ADD CONSTRAINT qa_results_checklist_item_id_fkey FOREIGN KEY (checklist_item_id) REFERENCES public.checklist_items(id) ON UPDATE CASCADE;


--
-- Name: qa_results qa_results_qa_check_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.qa_results
    ADD CONSTRAINT qa_results_qa_check_id_fkey FOREIGN KEY (qa_check_id) REFERENCES public.qa_checks(id) ON DELETE CASCADE;


--
-- Name: works_log works_log_employee_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.works_log
    ADD CONSTRAINT works_log_employee_id_fkey FOREIGN KEY (employee_id) REFERENCES public.employees(id) ON UPDATE CASCADE;


--
-- Name: works_log works_log_hardware_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.works_log
    ADD CONSTRAINT works_log_hardware_id_fkey FOREIGN KEY (hardware_id) REFERENCES public.hardware_units(id) ON UPDATE CASCADE;


--
-- Name: works_log works_log_work_type_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: postgres
--

ALTER TABLE ONLY public.works_log
    ADD CONSTRAINT works_log_work_type_id_fkey FOREIGN KEY (work_type_id) REFERENCES public.work_types(id) ON UPDATE CASCADE;


--
-- PostgreSQL database dump complete
--

