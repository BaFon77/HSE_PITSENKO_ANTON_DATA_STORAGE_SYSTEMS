-- Первый запуск - разделы 1–5, повторный - раздел 5.
-- Дата задаётся в начале раздела 5.

-- 1. Создание схем
CREATE SCHEMA IF NOT EXISTS postgresql.dds;
CREATE SCHEMA IF NOT EXISTS postgresql.stg;

-- 2. Копирование таблиц из tiny в PostgreSQL

CREATE TABLE IF NOT EXISTS postgresql.stg.region AS
SELECT * FROM tpch.tiny.region;

CREATE TABLE IF NOT EXISTS postgresql.stg.nation AS
SELECT * FROM tpch.tiny.nation;

CREATE TABLE IF NOT EXISTS postgresql.stg.customer AS
SELECT * FROM tpch.tiny.customer;

CREATE TABLE IF NOT EXISTS postgresql.stg.supplier AS
SELECT * FROM tpch.tiny.supplier;

CREATE TABLE IF NOT EXISTS postgresql.stg.part AS
SELECT * FROM tpch.tiny.part;

CREATE TABLE IF NOT EXISTS postgresql.stg.partsupp AS
SELECT * FROM tpch.tiny.partsupp;

CREATE TABLE IF NOT EXISTS postgresql.stg.orders AS
SELECT * FROM tpch.tiny.orders;

CREATE TABLE IF NOT EXISTS postgresql.stg.lineitem AS
SELECT * FROM tpch.tiny.lineitem;

-- 3. Расчёт ключей и hashdiff в представлениях

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_region AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''region'', t.regionkey))) AS region_hk,
       upper(md5(json_build_array(
           t.name, t.comment
       )::text)) AS hashdiff
FROM stg.region t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_nation AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''nation'', t.nationkey))) AS nation_hk,
       upper(md5(concat_ws('':'', ''nation_region'', t.nationkey, t.regionkey))) AS nation_region_hk,
       upper(md5(concat_ws('':'', ''region'', t.regionkey))) AS region_hk,
       upper(md5(json_build_array(
           t.name, t.comment
       )::text)) AS hashdiff
FROM stg.nation t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_customer AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''customer'', t.custkey))) AS customer_hk,
       upper(md5(concat_ws('':'', ''customer_nation'', t.custkey, t.nationkey))) AS customer_nation_hk,
       upper(md5(concat_ws('':'', ''nation'', t.nationkey))) AS nation_hk,
       upper(md5(json_build_array(
           t.name, t.address, t.phone, t.acctbal, t.mktsegment, t.comment
       )::text)) AS hashdiff
FROM stg.customer t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_supplier AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''supplier'', t.suppkey))) AS supplier_hk,
       upper(md5(concat_ws('':'', ''supplier_nation'', t.suppkey, t.nationkey))) AS supplier_nation_hk,
       upper(md5(concat_ws('':'', ''nation'', t.nationkey))) AS nation_hk,
       upper(md5(json_build_array(
           t.name, t.address, t.phone, t.acctbal, t.comment
       )::text)) AS hashdiff
FROM stg.supplier t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_part AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''part'', t.partkey))) AS part_hk,
       upper(md5(json_build_array(
           t.name, t.mfgr, t.brand, t.type, t.size, t.container, t.retailprice, t.comment
       )::text)) AS hashdiff
FROM stg.part t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_orders AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''orders'', t.orderkey))) AS orders_hk,
       upper(md5(concat_ws('':'', ''orders_customer'', t.orderkey, t.custkey))) AS orders_customer_hk,
       upper(md5(concat_ws('':'', ''customer'', t.custkey))) AS customer_hk,
       upper(md5(json_build_array(
           t.orderstatus, t.totalprice, t.orderdate, t.orderpriority, t.clerk, t.shippriority, t.comment
       )::text)) AS hashdiff
FROM stg.orders t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_partsupp AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''partsupp'', t.partkey, t.suppkey))) AS partsupp_hk,
       upper(md5(concat_ws('':'', ''part'', t.partkey))) AS part_hk,
       upper(md5(concat_ws('':'', ''supplier'', t.suppkey))) AS supplier_hk,
       upper(md5(json_build_array(
           t.availqty, t.supplycost, t.comment
       )::text)) AS hashdiff
FROM stg.partsupp t
');

CALL postgresql.system.execute('
CREATE OR REPLACE VIEW stg.v_lineitem AS
SELECT t.*,
       upper(md5(concat_ws('':'', ''lineitem'', t.orderkey, t.linenumber))) AS lineitem_hk,
       upper(md5(concat_ws('':'', ''lineitem_orders'', t.orderkey, t.linenumber))) AS lineitem_orders_hk,
       upper(md5(concat_ws('':'', ''orders'', t.orderkey))) AS orders_hk,
       upper(md5(concat_ws('':'', ''lineitem_part_supplier'', t.orderkey, t.linenumber, t.partkey, t.suppkey))) AS lineitem_part_supplier_hk,
       upper(md5(concat_ws('':'', ''part'', t.partkey))) AS part_hk,
       upper(md5(concat_ws('':'', ''supplier'', t.suppkey))) AS supplier_hk,
       upper(md5(json_build_array(
           t.quantity, t.extendedprice, t.discount, t.tax,
           t.returnflag, t.linestatus, t.shipdate, t.commitdate, t.receiptdate,
           t.shipinstruct, t.shipmode, t.comment
       )::text)) AS hashdiff
FROM stg.lineitem t
');

-- 4. Создание таблиц DDS

-- Хабы
CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_region (
    hk varchar(32) PRIMARY KEY,
    regionkey bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (regionkey)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_nation (
    hk varchar(32) PRIMARY KEY,
    nationkey bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (nationkey)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_customer (
    hk varchar(32) PRIMARY KEY,
    custkey bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (custkey)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_supplier (
    hk varchar(32) PRIMARY KEY,
    suppkey bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (suppkey)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_part (
    hk varchar(32) PRIMARY KEY,
    partkey bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (partkey)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_orders (
    hk varchar(32) PRIMARY KEY,
    orderkey bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (orderkey)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.hub_lineitem (
    hk varchar(32) PRIMARY KEY,
    orderkey bigint NOT NULL,
    linenumber bigint NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (orderkey, linenumber)
)
');

-- Линки
CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_nation_region (
    hk varchar(32) PRIMARY KEY,
    nation_hk varchar(32) NOT NULL REFERENCES dds.hub_nation (hk),
    region_hk varchar(32) NOT NULL REFERENCES dds.hub_region (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (nation_hk, region_hk)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_customer_nation (
    hk varchar(32) PRIMARY KEY,
    customer_hk varchar(32) NOT NULL REFERENCES dds.hub_customer (hk),
    nation_hk varchar(32) NOT NULL REFERENCES dds.hub_nation (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (customer_hk, nation_hk)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_supplier_nation (
    hk varchar(32) PRIMARY KEY,
    supplier_hk varchar(32) NOT NULL REFERENCES dds.hub_supplier (hk),
    nation_hk varchar(32) NOT NULL REFERENCES dds.hub_nation (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (supplier_hk, nation_hk)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_orders_customer (
    hk varchar(32) PRIMARY KEY,
    orders_hk varchar(32) NOT NULL REFERENCES dds.hub_orders (hk),
    customer_hk varchar(32) NOT NULL REFERENCES dds.hub_customer (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (orders_hk, customer_hk)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_partsupp (
    hk varchar(32) PRIMARY KEY,
    part_hk varchar(32) NOT NULL REFERENCES dds.hub_part (hk),
    supplier_hk varchar(32) NOT NULL REFERENCES dds.hub_supplier (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (part_hk, supplier_hk)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_lineitem_orders (
    hk varchar(32) PRIMARY KEY,
    lineitem_hk varchar(32) NOT NULL REFERENCES dds.hub_lineitem (hk),
    orders_hk varchar(32) NOT NULL REFERENCES dds.hub_orders (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (lineitem_hk, orders_hk)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.link_lineitem_part_supplier (
    hk varchar(32) PRIMARY KEY,
    lineitem_hk varchar(32) NOT NULL REFERENCES dds.hub_lineitem (hk),
    part_hk varchar(32) NOT NULL REFERENCES dds.hub_part (hk),
    supplier_hk varchar(32) NOT NULL REFERENCES dds.hub_supplier (hk),
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    UNIQUE (lineitem_hk, part_hk, supplier_hk)
)
');

-- Сателлиты
CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_region (
    hk varchar(32) NOT NULL REFERENCES dds.hub_region (hk),
    name varchar,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_nation (
    hk varchar(32) NOT NULL REFERENCES dds.hub_nation (hk),
    name varchar,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_customer (
    hk varchar(32) NOT NULL REFERENCES dds.hub_customer (hk),
    name varchar,
    address varchar,
    phone varchar,
    acctbal double precision,
    mktsegment varchar,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_supplier (
    hk varchar(32) NOT NULL REFERENCES dds.hub_supplier (hk),
    name varchar,
    address varchar,
    phone varchar,
    acctbal double precision,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_part (
    hk varchar(32) NOT NULL REFERENCES dds.hub_part (hk),
    name varchar,
    mfgr varchar,
    brand varchar,
    type varchar,
    size bigint,
    container varchar,
    retailprice double precision,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_orders (
    hk varchar(32) NOT NULL REFERENCES dds.hub_orders (hk),
    orderstatus varchar,
    totalprice double precision,
    orderdate date,
    orderpriority varchar,
    clerk varchar,
    shippriority bigint,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_partsupp (
    hk varchar(32) NOT NULL REFERENCES dds.link_partsupp (hk),
    availqty bigint,
    supplycost double precision,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

CALL postgresql.system.execute('
CREATE TABLE IF NOT EXISTS dds.sat_lineitem (
    hk varchar(32) NOT NULL REFERENCES dds.hub_lineitem (hk),
    quantity double precision,
    extendedprice double precision,
    discount double precision,
    tax double precision,
    returnflag varchar,
    linestatus varchar,
    shipdate date,
    commitdate date,
    receiptdate date,
    shipinstruct varchar,
    shipmode varchar,
    comment varchar,
    hashdiff varchar(32) NOT NULL,
    load_ts timestamp(6) NOT NULL,
    record_source varchar(100) NOT NULL,
    PRIMARY KEY (hk, load_ts)
)
');

-- 5. Загрузка DDS
-- Для загрузки за день замените NULL на DATE '1996-01-02'.
@set load_day = NULL

USE postgresql.dds;

INSERT INTO hub_region (hk, regionkey, load_ts, record_source)
SELECT t.region_hk, t.regionkey,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_region t
LEFT JOIN hub_region d ON d.hk = t.region_hk
WHERE d.hk IS NULL;

INSERT INTO hub_nation (hk, nationkey, load_ts, record_source)
SELECT t.nation_hk, t.nationkey,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_nation t
LEFT JOIN hub_nation d ON d.hk = t.nation_hk
WHERE d.hk IS NULL;

INSERT INTO hub_customer (hk, custkey, load_ts, record_source)
SELECT t.customer_hk, t.custkey,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_customer t
LEFT JOIN hub_customer d ON d.hk = t.customer_hk
WHERE d.hk IS NULL;

INSERT INTO hub_supplier (hk, suppkey, load_ts, record_source)
SELECT t.supplier_hk, t.suppkey,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_supplier t
LEFT JOIN hub_supplier d ON d.hk = t.supplier_hk
WHERE d.hk IS NULL;

INSERT INTO hub_part (hk, partkey, load_ts, record_source)
SELECT t.part_hk, t.partkey,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_part t
LEFT JOIN hub_part d ON d.hk = t.part_hk
WHERE d.hk IS NULL;

INSERT INTO link_nation_region (hk, nation_hk, region_hk, load_ts, record_source)
SELECT t.nation_region_hk, t.nation_hk,
       t.region_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_nation t
LEFT JOIN link_nation_region d ON d.hk = t.nation_region_hk
WHERE d.hk IS NULL;

INSERT INTO link_customer_nation (hk, customer_hk, nation_hk, load_ts, record_source)
SELECT t.customer_nation_hk, t.customer_hk,
       t.nation_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_customer t
LEFT JOIN link_customer_nation d ON d.hk = t.customer_nation_hk
WHERE d.hk IS NULL;

INSERT INTO link_supplier_nation (hk, supplier_hk, nation_hk, load_ts, record_source)
SELECT t.supplier_nation_hk, t.supplier_hk,
       t.nation_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_supplier t
LEFT JOIN link_supplier_nation d ON d.hk = t.supplier_nation_hk
WHERE d.hk IS NULL;

INSERT INTO link_partsupp (hk, part_hk, supplier_hk, load_ts, record_source)
SELECT t.partsupp_hk, t.part_hk,
       t.supplier_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_partsupp t
LEFT JOIN link_partsupp d ON d.hk = t.partsupp_hk
WHERE d.hk IS NULL;

INSERT INTO sat_region (hk, name, comment, hashdiff, load_ts, record_source)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_region
    GROUP BY hk
)
SELECT t.region_hk, t.name, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_region t
LEFT JOIN latest d ON d.hk = t.region_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff;

INSERT INTO sat_nation (hk, name, comment, hashdiff, load_ts, record_source)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_nation
    GROUP BY hk
)
SELECT t.nation_hk, t.name, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_nation t
LEFT JOIN latest d ON d.hk = t.nation_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff;

INSERT INTO sat_customer (
    hk, name, address, phone, acctbal, mktsegment, comment, hashdiff, load_ts, record_source
)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_customer
    GROUP BY hk
)
SELECT t.customer_hk, t.name, t.address, t.phone, t.acctbal, t.mktsegment, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_customer t
LEFT JOIN latest d ON d.hk = t.customer_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff;

INSERT INTO sat_supplier (
    hk, name, address, phone, acctbal, comment, hashdiff, load_ts, record_source
)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_supplier
    GROUP BY hk
)
SELECT t.supplier_hk, t.name, t.address, t.phone, t.acctbal, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_supplier t
LEFT JOIN latest d ON d.hk = t.supplier_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff;

INSERT INTO sat_part (
    hk, name, mfgr, brand, type, size, container, retailprice, comment, hashdiff, load_ts, record_source
)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_part
    GROUP BY hk
)
SELECT t.part_hk, t.name, t.mfgr, t.brand, t.type, t.size, t.container, t.retailprice, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_part t
LEFT JOIN latest d ON d.hk = t.part_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff;

INSERT INTO sat_partsupp (hk, availqty, supplycost, comment, hashdiff, load_ts, record_source)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_partsupp
    GROUP BY hk
)
SELECT t.partsupp_hk, t.availqty, t.supplycost, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_partsupp t
LEFT JOIN latest d ON d.hk = t.partsupp_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff;

INSERT INTO hub_orders (hk, orderkey, load_ts, record_source)
SELECT t.orders_hk, t.orderkey,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_orders t
LEFT JOIN hub_orders d ON d.hk = t.orders_hk
WHERE d.hk IS NULL
  AND (CAST(${load_day} AS date) IS NULL OR t.orderdate = CAST(${load_day} AS date));

INSERT INTO hub_lineitem (hk, orderkey, linenumber, load_ts, record_source)
SELECT t.lineitem_hk, t.orderkey, t.linenumber,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_lineitem t
LEFT JOIN postgresql.stg.v_orders o ON o.orderkey = t.orderkey
LEFT JOIN hub_lineitem d ON d.hk = t.lineitem_hk
WHERE d.hk IS NULL
  AND (CAST(${load_day} AS date) IS NULL OR o.orderdate = CAST(${load_day} AS date));

INSERT INTO link_orders_customer (hk, orders_hk, customer_hk, load_ts, record_source)
SELECT t.orders_customer_hk, t.orders_hk,
       t.customer_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_orders t
LEFT JOIN link_orders_customer d ON d.hk = t.orders_customer_hk
WHERE d.hk IS NULL
  AND (CAST(${load_day} AS date) IS NULL OR t.orderdate = CAST(${load_day} AS date));

INSERT INTO link_lineitem_orders (hk, lineitem_hk, orders_hk, load_ts, record_source)
SELECT t.lineitem_orders_hk, t.lineitem_hk,
       t.orders_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_lineitem t
LEFT JOIN postgresql.stg.v_orders o ON o.orderkey = t.orderkey
LEFT JOIN link_lineitem_orders d ON d.hk = t.lineitem_orders_hk
WHERE d.hk IS NULL
  AND (CAST(${load_day} AS date) IS NULL OR o.orderdate = CAST(${load_day} AS date));

INSERT INTO link_lineitem_part_supplier (hk, lineitem_hk, part_hk, supplier_hk, load_ts, record_source)
SELECT t.lineitem_part_supplier_hk, t.lineitem_hk,
       t.part_hk,
       t.supplier_hk,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_lineitem t
LEFT JOIN postgresql.stg.v_orders o ON o.orderkey = t.orderkey
LEFT JOIN link_lineitem_part_supplier d ON d.hk = t.lineitem_part_supplier_hk
WHERE d.hk IS NULL
  AND (CAST(${load_day} AS date) IS NULL OR o.orderdate = CAST(${load_day} AS date));

INSERT INTO sat_orders (
    hk, orderstatus, totalprice, orderdate, orderpriority, clerk, shippriority, comment, hashdiff, load_ts, record_source
)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_orders
    GROUP BY hk
)
SELECT t.orders_hk, t.orderstatus, t.totalprice, t.orderdate, t.orderpriority, t.clerk, t.shippriority, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_orders t
LEFT JOIN latest d ON d.hk = t.orders_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff
  AND (CAST(${load_day} AS date) IS NULL OR t.orderdate = CAST(${load_day} AS date));

INSERT INTO sat_lineitem (
    hk, quantity, extendedprice, discount, tax,
    returnflag, linestatus, shipdate, commitdate, receiptdate,
    shipinstruct, shipmode, comment, hashdiff, load_ts, record_source
)
WITH latest AS (
    SELECT hk, max_by(hashdiff, load_ts) AS hashdiff
    FROM sat_lineitem
    GROUP BY hk
)
SELECT t.lineitem_hk, t.quantity, t.extendedprice, t.discount, t.tax,
       t.returnflag, t.linestatus, t.shipdate, t.commitdate, t.receiptdate,
       t.shipinstruct, t.shipmode, t.comment,
       t.hashdiff,
       CAST(current_timestamp(6) AT TIME ZONE 'UTC' AS timestamp(6)), 'tpch.tiny'
FROM postgresql.stg.v_lineitem t
LEFT JOIN postgresql.stg.v_orders o ON o.orderkey = t.orderkey
LEFT JOIN latest d ON d.hk = t.lineitem_hk
WHERE t.hashdiff IS DISTINCT FROM d.hashdiff
  AND (CAST(${load_day} AS date) IS NULL OR o.orderdate = CAST(${load_day} AS date));
