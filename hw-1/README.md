# ДЗ-1: ETL из REST API через S3 (MinIO) в PostgreSQL

## Цель

ETL-пайплайн получает официальные курсы валют из публичного REST API, сохраняет сырой JSON в S3-совместимое хранилище MinIO и загружает очищенные данные в PostgreSQL.

## Источник данных

- **Название и тип:** [JSON Daily Exchange Rates](https://www.cbr-xml-daily.ru/) — публичный REST API с ежедневными курсами валют Банка России.
- **Endpoint:** `GET https://www.cbr-xml-daily.ru/daily_json.js`.
- **Объём:** API возвращает одну полную дневную пачку из 54 валют. Пагинация отсутствует по контракту API, поэтому один HTTP-запрос является полным Extract.
- **Почему выбран:** API доступен без VPN и ключей, стабильно возвращает JSON, а данные имеют практическую ценность.

### Схема источника

| Поле | Тип | Описание |
| --- | --- | --- |
| `Date` | datetime string | Дата актуальности курсов |
| `Valute.{CODE}.NumCode` | string | Цифровой код валюты |
| `Valute.{CODE}.CharCode` | string | Буквенный код, например USD |
| `Valute.{CODE}.Nominal` | integer | Номинал валюты |
| `Valute.{CODE}.Name` | string | Название валюты |
| `Valute.{CODE}.Value` | number | Текущий курс в рублях |
| `Valute.{CODE}.Previous` | number | Курс предыдущего дня |

Пример записи для USD:

```json
{
  "ID": "R01235",
  "NumCode": "840",
  "CharCode": "USD",
  "Nominal": 1,
  "Name": "Доллар США",
  "Value": 82.2732,
  "Previous": 82.1265
}
```

## S3 / MinIO landing zone

Ноутбук создаёт bucket `landing-zone`, если он отсутствует, и сохраняет сырой ответ API:

```text
s3://landing-zone/exchange_rates/cbr_daily_rates.json
```

Повторный запуск перезаписывает объект по тому же ключу.

## Целевая таблица

Таблица `raw.exchange_rates` создаётся [`init/init.sql`](init/init.sql).

| Поле | Тип PostgreSQL | Описание |
| --- | --- | --- |
| `rate_date`, `currency_code` | `DATE`, `CHAR(3)` | Составной первичный ключ |
| `numeric_code` | `INTEGER` | Цифровой код валюты |
| `currency_name` | `TEXT` | Название валюты |
| `nominal` | `INTEGER` | Номинал |
| `rate`, `previous_rate`, `rate_delta` | `NUMERIC(12,4)` | Текущий, предыдущий курс и их разница |
| `source_url` | `TEXT` | Endpoint API |
| `loaded_at`, `updated_at` | `TIMESTAMPTZ` | Метки загрузки |

## Архитектура

```mermaid
flowchart LR
    API["CBR Daily Rates REST API"]
    NB["notebooks/etl.ipynb"]
    S3["MinIO S3\ns3://landing-zone/exchange_rates/...json"]
    DB[("PostgreSQL 15\nraw.exchange_rates")]
    API -->|"Extract: HTTP JSON"| NB
    NB -->|"Landing: put_object"| S3
    S3 -->|"Extract: get_object"| NB
    NB -->|"Transform + UPSERT"| DB
```

## Запуск

```bash
copy .env.example .env
docker compose up -d
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
python -m ipykernel install --user --name hw1-etl --display-name "Python (hw-1)"
jupyter lab notebooks/etl.ipynb
```

В Jupyter выберите ядро **Python (hw-1)** и выполните все ячейки. Проверка результата:

```bash
docker compose exec postgres psql -U etl_user -d etl_db -c "SELECT COUNT(*) FROM raw.exchange_rates;"
```

## Идемпотентность и улучшения

MinIO перезаписывает объект по одному ключу, а PostgreSQL использует `ON CONFLICT (rate_date, currency_code) DO UPDATE`; повторный запуск в тот же день не создаёт дубли. В дальнейшем можно версионировать файлы по дате и оркестрировать загрузку Airflow.
