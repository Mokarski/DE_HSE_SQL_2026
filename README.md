# DE_HSE_SQL_2026
Репозиторий по дисциплине SQL направления Инженерия Данных 
<div align="center">

# 🏭 YADRO FAB DUBNA — Project Database

**Проектная база данных производственной площадки YADRO FAB DUBNA (ООО «КНС Групп»)**

Курс «SQL: моделирование и управление базами данных» · PostgreSQL 17 · Debian 12

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-blue?logo=postgresql&logoColor=white)
![PL/pgSQL](https://img.shields.io/badge/PL%2FpgSQL-триггеры%20и%20функции-orange)
![Tables](https://img.shields.io/badge/таблиц-10%20в%203НФ-success)
![License](https://img.shields.io/badge/учебный%20проект-Финальное%20задание-informational)

</div>

---

## 📋 О проекте

Завод **YADRO FAB DUBNA** выпускает серверы **VEGMAN**, сетевые коммутаторы
**KORNFELD** и серверные стойки **RACKSCALE**. Рассматриваемый бизнес-процесс:
сборка → установка ПО → настройка сети → контроль качества (QA).

**Проблема.** Учёт работ и дефектов ведётся в разрозненных таблицах, нет истории
по серийному номеру, затруднена аналитика по браку и производительности инженеров.

**Решение.** Единая реляционная БД `yadro_fab`:

 🗂 централизованное хранение информации об оборудовании, персонале, работах и проверках QA;
 🔍 прослеживаемость истории каждого экземпляра по серийному номеру;
 ⚙️ автоматический пересчёт оценки QA и выявление брака по моделям (триггеры);
 📊 оперативная аналитика по инженерам, стойкам и моделям (7 демонстрационных запросов).

---

## 🗺 Структура базы данных

```text
┌───────────────────┐        ┌───────────────────┐        ┌───────────────────┐
│     employees     │        │  equipment_models │        │       racks       │
├───────────────────┤        ├───────────────────┤        ├───────────────────┤
│ id (PK)           │        │ id (PK)           │        │ id (PK)           │
│ full_name         │        │ model_name (UQ)   │        │ rack_number (UQ)  │
│ role              │        │ category          │        │ zone              │
│ department        │        └─────────┬─────────┘        │ status            │
└─────────┬─────────┘                  │ 1                └─────────┬─────────┘
          │ 1                          │                            │ 1
          │                            ▼ N                          ▼ N
          │                  ┌───────────────────┐        ┌───────────────────┐
          │                  │  hardware_units   │◄───────┤   (rack_id FK)    │
          │                  ├───────────────────┤        └───────────────────┘
          │                  │ id (PK)           │
          │                  │ serial_number (UQ)│
          │                  │ model_id (FK)     │
          │                  │ rack_id (FK)      │
          │                  └───┬───────────┬───┘
          │ N                    │ 1         │ 1
          ▼                      ▼ N         ▼ N
┌───────────────────┐   ┌───────────────────┐   ┌───────────────────┐
│     works_log     │   │     qa_checks     │   │  checklist_items  │
├───────────────────┤   ├───────────────────┤   ├───────────────────┤
│ id (PK)           │   │ id (PK)           │   │ id (PK)           │
│ hardware_id (FK)  │   │ hardware_id (FK)  │   │ item_name (UQ)    │
│ employee_id (FK)  │   │ inspector_id (FK) │   └─────────┬─────────┘
│ work_type_id (FK) │   │ check_date        │             │ 1
│ work_date         │   │ total_score       │             │
│ duration_minutes  │   │ is_passed         │             ▼ N
└─────────┬─────────┘   └───┬───────────┬───┘   ┌───────────────────┐
          │                 │ 1         │ 1     │    qa_results     │
          │                 ▼ N         ▼ N     ├───────────────────┤
          │         ┌───────────────────┐       │ id (PK)           │
          │         │     defects       │       │ qa_check_id (FK)  │
          │         ├───────────────────┤       │ checklist_item_id │
          │         │ id (PK)           │       │ is_successful     │
          │         │ qa_check_id (FK)  │       └───────────────────┘
          │         │ description       │
          │         │ severity          │
          │         └───────────────────┘
          │
          ▼ N
┌───────────────────┐
│    work_types     │
├───────────────────┤
│ id (PK)           │
│ work_name (UQ)    │
└───────────────────┘
```

| Сущность | Отношение | PK | Внешние ключи |
|---|---|---|---|
| Сотрудник | `employees` | id | — |
| Модель оборудования | `equipment_models` | id | — |
| Стойка | `racks` | id | — |
| Единица оборудования | `hardware_units` | id | model_id, rack_id |
| Тип работ | `work_types` | id | — |
| Журнал работ | `works_log` | id | hardware_id, employee_id, work_type_id |
| QA-проверка | `qa_checks` | id | hardware_id, inspector_id |
| Пункт чек-листа | `checklist_items` | id | — |
| Результат по пункту | `qa_results` | id | qa_check_id, checklist_item_id |
| Дефект | `defects` | id | qa_check_id |

> 🧮 Все 10 отношений находятся в **3НФ / BCNF**.

---

## 🏗 Как устроен конвейер данных

```text
 equipment_models ──1:N──► hardware_units ──1:N──► works_log ──N:1──► employees / work_types
                                 │
                                 └──1:N──► qa_checks ──1:N──► qa_results ──N:1──► checklist_items
                                               │
                                               ▼
                                          триггер trg_qa_recalc_score
                               (AFTER INSERT/UPDATE/DELETE ON qa_results)
                                               │
                                               ▼
                                    total_score = успех × 100 / пунктов
                                    is_passed  = total_score ≥ 80 %
                                               │
                                               ▼
                                          defects (1:N)
```

```text
 INSERT INTO hardware_units
        │
        ▼
 BEFORE-триггер trg_check_serial_format
        │
        ├── категория «Сервер»     → префикс VEGMAN-…
        ├── категория «Коммутатор» → префикс KORNFELD-…
        └── категория «Стойка»     → префикс RACKSCALE-…
        │
        ├── префикс не совпал → RAISE EXCEPTION → вставка отклонена
        └── префикс совпал    → строка сохранена
```

---

## 📁 Структура репозитория

```text
yadro-final-project/
├── README.md                  ← вы здесь
├── run_final_project.sh       ← запуск всего проекта одной командой
├── sql/
│   ├── schema.sql             ← DDL: 10 таблиц, ограничения, индексы, представление
│   ├── functions.sql          ← триггеры и хранимые функции (PL/pgSQL)
│   └── data.sql               ← тестовые данные
├── queries/
│   ├── query1.sql … query7.sql← демонстрационные запросы
├── backup/
│   └── yadro_fab_backup.sql   ← резервная копия (pg_dump)
└── report/
    └── Отчет_Финальное_задание_YADRO_FAB.docx
└── screenshots/
    └── Снимки экранов виртуальной машины с развернутым проектом
```

---

## 🚀 Быстрый старт

```bash
# 1. Создать базу данных
su postgres -c "psql -c 'CREATE DATABASE yadro_fab;'"

# 2. Запустить весь проект
sudo bash run_final_project.sh
```

Скрипт последовательно выполнит:

```text
CREATE DATABASE yadro_fab
        │
        ▼
schema.sql ──► functions.sql ──► data.sql ──► проверка триггера
                                              (ожидаемая ошибка WRONG-0001)
        │
        ▼
хранимые функции → 7 запросов (query1…query7) → pg_dump
        │
        ▼
backup/yadro_fab_backup.sql   +   лог прогона /root/final_project_output.txt
```

Запросы можно запускать и по отдельности:

```bash
psql -d yadro_fab -f queries/query1.sql -U postgres   # извне
```

```sql
\i queries/query1.sql                                  -- изнутри psql
```

---

## ⚙️ Триггеры и хранимые функции

| Объект | Тип | Что делает |
|---|---|---|
| `fn_qa_recalc_score()` | триггерная функция | Пересчитывает `total_score` (процент успешных пунктов) и `is_passed` (порог 80 %) при любом изменении `qa_results` |
| `fn_check_serial_format()` | триггерная функция | Проверяет префикс серийного номера по категории модели |
| `fn_engineer_workload(start, end)` | хранимая функция | Нагрузка инженеров за период: число работ, суммарные и средние минуты |
| `fn_model_defect_rate()` | хранимая функция | Доля брака по моделям оборудования |

Демонстрация защиты триггера:

```text
INSERT INTO hardware_units (serial_number, model_id, rack_id)
VALUES ('WRONG-0001', 1, 1);
→ ОШИБКА: Серийный номер сервера должен начинаться с VEGMAN-
```

---

## 🔎 Демонстрационные запросы

| # | Файл | Задача | Техники |
|---|---|---|---|
| 1 | `query1.sql` | Серверы в стойках RACKSCALE, не прошедшие QA, с дефектами | JOIN ×4 + LEFT JOIN |
| 2 | `query2.sql` | Средний балл QA по инженерам за последний месяц | JOIN + GROUP BY |
| 3 | `query3.sql` | Коммутаторы KORNFELD без настройки сети в текущем месяце | подзапрос NOT EXISTS |
| 4 | `query4.sql` | Модель VEGMAN, чаще всего возвращавшаяся из-за охлаждения | JOIN ×4 + GROUP BY + LIMIT |
| 5 | `query5.sql` | Рейтинг инженеров по успешным стойкам за квартал | CTE + `rank()` |
| 6 | `query6.sql` | Оборудование с числом дефектов выше среднего | коррелированный подзапрос |
| 7 | `query7.sql` | Статистика по моделям: pass rate и рейтинг | CTE + FILTER + `rank()` |

Пример вывода (запрос 5):

```text
   full_name   | racks_cnt | rank_position
---------------+-----------+---------------
 Иванов Иван   |         2 |             1
 Петров Пётр   |         2 |             1
 Сидоров Сидор |         1 |             3
(3 строки)
```

---

## ✅ Покрытие требований финального задания

```text
Требование                            | Реализация
--------------------------------------+--------------------------------------------
Число таблиц 8–10                     | 10 таблиц
Триггеров и триггерных функций ≥ 2    | 2 триггера + 2 триггерные функции
Хранимых функций (не триггерных) ≥ 2  | fn_engineer_workload, fn_model_defect_rate
Запросов ≥ 5                          | 7 запросов
Подзапрос ≥ 1                         | query3 (NOT EXISTS), query6 (коррелированный)
JOIN ≥ 3 запросов                     | query1…query7
CTE (WITH) ≥ 1                        | query5, query7
Оконные функции ≥ 1                   | query5 (rank), query7 (rank)
Резервная копия pg_dump               | backup/yadro_fab_backup.sql
Нормальные формы обоснованы           | Все 10 отношений в 3НФ/BCNF
```

---

## 💾 Резервное копирование и восстановление

```bash
# создать дамп
su postgres -c "pg_dump -d yadro_fab -f backup/yadro_fab_backup.sql"

# восстановить базу с нуля
su postgres -c "psql -c 'CREATE DATABASE yadro_fab;'"
su postgres -c "psql -d yadro_fab -f backup/yadro_fab_backup.sql"
```

Дамп содержит DDL всех таблиц, индексов, представления `v_hardware_full`,
триггеров, функций и все тестовые данные.

---

## 🎓 Ограничения целостности

```text
employees        : CHECK role IN ('инженер','QA')
equipment_models : CHECK category IN ('Сервер','Коммутатор','Стойка')
racks            : CHECK status IN ('Собирается','Готова','На проверке')
works_log        : CHECK duration_minutes > 0
defects          : CHECK severity IN ('Критичный','Средний','Низкий')
qa_results       : UNIQUE (qa_check_id, checklist_item_id)
hardware_units   : UNIQUE serial_number + префикс-контроль триггером
все FK           : ON UPDATE CASCADE
qa_results, defects : ON DELETE CASCADE
```

---

<div align="center">

**PostgreSQL 17 · PL/pgSQL · учебный проект**

_Собрано с ❤️ для курса «SQL: моделирование и управление базами данных»_

</div>
