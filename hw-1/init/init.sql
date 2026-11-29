CREATE SCHEMA IF NOT EXISTS raw;

CREATE TABLE IF NOT EXISTS raw.exchange_rates (
    rate_date DATE NOT NULL,
    currency_code CHAR(3) NOT NULL,
    numeric_code INTEGER NOT NULL,
    currency_name TEXT NOT NULL,
    nominal INTEGER NOT NULL,
    rate NUMERIC(12, 4) NOT NULL,
    previous_rate NUMERIC(12, 4) NOT NULL,
    rate_delta NUMERIC(12, 4) NOT NULL,
    source_url TEXT NOT NULL,
    loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (rate_date, currency_code)
);
