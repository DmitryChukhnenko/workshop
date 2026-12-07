-- Учебная база wine_retail. Запуск одним подключением с остановкой при ошибке.
-- Совместимость проверена на MariaDB 10.2.44, MariaDB 10.4.34 и MySQL 8.0.46.

-- Для чистого развёртывания имя wine_retail должно быть свободно.

-- 04_schema.sql

-- Модель wine_retail адаптирована из Chukhnenko_IST04_25.mwb / .sql.
-- Запуск на чистом MySQL 8.0.17+. Имя wine_retail должно быть свободно.
SET NAMES utf8mb4;
CREATE DATABASE wine_retail CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE wine_retail;

CREATE TABLE country (
    country_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    name VARCHAR(100) NOT NULL COMMENT 'Название страны',
    PRIMARY KEY (country_id),
    UNIQUE KEY uq_country_name (name)
) ENGINE=InnoDB COMMENT='Страна';

CREATE TABLE region (
    region_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    country_id INT NOT NULL,
    name VARCHAR(150) NOT NULL COMMENT 'Наименование региона',
    PRIMARY KEY (region_id),
    UNIQUE KEY uq_region_country_name (country_id, name),
    CONSTRAINT fk_region_country_id FOREIGN KEY (country_id) REFERENCES country (country_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Регион';

CREATE TABLE settlement (
    settlement_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    region_id INT NOT NULL,
    name VARCHAR(150) NOT NULL COMMENT 'Наименование населённого пункта',
    PRIMARY KEY (settlement_id),
    KEY ix_settlement_region_name (region_id, name),
    CONSTRAINT fk_settlement_region_id FOREIGN KEY (region_id) REFERENCES region (region_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Населённый пункт';

CREATE TABLE street (
    street_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    settlement_id INT NOT NULL,
    name VARCHAR(150) NOT NULL COMMENT 'Название улицы',
    PRIMARY KEY (street_id),
    UNIQUE KEY uq_street_settlement_name (settlement_id, name),
    CONSTRAINT fk_street_settlement_id FOREIGN KEY (settlement_id) REFERENCES settlement (settlement_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Улица';

CREATE TABLE house (
    house_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    street_id INT NOT NULL,
    number VARCHAR(32) NOT NULL COMMENT 'Номер или обозначение дома',
    PRIMARY KEY (house_id),
    UNIQUE KEY uq_house_street_number (street_id, number),
    CONSTRAINT fk_house_street_id FOREIGN KEY (street_id) REFERENCES street (street_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Дом';

CREATE TABLE apartment (
    apartment_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    house_id INT NOT NULL,
    number VARCHAR(32) NOT NULL COMMENT 'Номер квартиры или помещения',
    PRIMARY KEY (apartment_id),
    UNIQUE KEY uq_apartment_house_number (house_id, number),
    CONSTRAINT fk_apartment_house_id FOREIGN KEY (house_id) REFERENCES house (house_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Квартира / помещение';

CREATE TABLE shop (
    shop_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    name VARCHAR(150) NOT NULL COMMENT 'Наименование магазина',
    apartment_id INT NOT NULL COMMENT 'Адрес магазина через адресную иерархию',
    PRIMARY KEY (shop_id),
    CONSTRAINT fk_shop_apartment_id FOREIGN KEY (apartment_id) REFERENCES apartment (apartment_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Магазины';

CREATE TABLE client (
    client_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    surname VARCHAR(64) NOT NULL COMMENT 'Фамилия',
    first_name VARCHAR(32) NOT NULL COMMENT 'Имя',
    patronymic VARCHAR(64) DEFAULT NULL COMMENT 'Отчество',
    birth_date DATE NOT NULL COMMENT 'Дата рождения',
    gender TINYINT DEFAULT NULL COMMENT '1 — мужской, 2 — женский',
    bonus_card_number VARCHAR(32) DEFAULT NULL COMMENT 'Текстовое значение с ведущими нулями',
    PRIMARY KEY (client_id),
    UNIQUE KEY uq_client_card (bonus_card_number),
    CONSTRAINT chk_client_gender CHECK (gender IN (1, 2)),
    CONSTRAINT chk_client_card CHECK (bonus_card_number <> '')
) ENGINE=InnoDB COMMENT='Клиенты';

CREATE TABLE job_position (
    job_position_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    name VARCHAR(100) NOT NULL COMMENT 'Наименование должности',
    salary DECIMAL(12,2) NOT NULL COMMENT 'Оклад',
    PRIMARY KEY (job_position_id),
    UNIQUE KEY uq_job_position_name (name),
    CONSTRAINT chk_job_salary CHECK (salary > 0)
) ENGINE=InnoDB COMMENT='Должность';

CREATE TABLE employee (
    employee_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    surname VARCHAR(64) NOT NULL COMMENT 'Фамилия',
    first_name VARCHAR(32) NOT NULL COMMENT 'Имя',
    patronymic VARCHAR(64) DEFAULT NULL COMMENT 'Отчество',
    birth_date DATE NOT NULL,
    gender TINYINT DEFAULT NULL COMMENT '1 — мужской, 2 — женский',
    employment_date DATE NOT NULL COMMENT 'Дата начала работы',
    dismissal_date DATE DEFAULT NULL COMMENT 'Дата увольнения',
    social_insurance_number CHAR(11) NOT NULL COMMENT 'СНИЛС, только цифры',
    tax_id CHAR(12) NOT NULL COMMENT 'ИНН физического лица',
    medical_book_number VARCHAR(32) DEFAULT NULL COMMENT 'Номер медицинской книжки',
    job_position_id INT NOT NULL,
    registration_apartment_id INT NOT NULL,
    residential_apartment_id INT NOT NULL,
    PRIMARY KEY (employee_id),
    UNIQUE KEY uq_employee_social_insurance_number (social_insurance_number),
    UNIQUE KEY uq_employee_tax_id (tax_id),
    KEY ix_employee_position_dates (job_position_id, employment_date, dismissal_date),
    CONSTRAINT chk_employee_gender CHECK (gender IN (1, 2)),
    CONSTRAINT chk_employee_dates CHECK (birth_date < employment_date AND (dismissal_date IS NULL OR dismissal_date >= employment_date)),
    CONSTRAINT fk_employee_job_position_id FOREIGN KEY (job_position_id) REFERENCES job_position (job_position_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_employee_registration_apartment FOREIGN KEY (registration_apartment_id) REFERENCES apartment (apartment_id) ON DELETE NO ACTION ON UPDATE NO ACTION,
    CONSTRAINT fk_employee_residential_apartment FOREIGN KEY (residential_apartment_id) REFERENCES apartment (apartment_id) ON DELETE NO ACTION ON UPDATE NO ACTION
) ENGINE=InnoDB COMMENT='Сотрудники';

CREATE TABLE contact (
    contact_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    client_id INT DEFAULT NULL,
    employee_id INT DEFAULT NULL,
    phone_number VARCHAR(32) DEFAULT NULL COMMENT 'Номер телефона',
    email VARCHAR(254) DEFAULT NULL COMMENT 'Адрес электронной почты',
    PRIMARY KEY (contact_id),
    CONSTRAINT chk_contact_owner CHECK ((client_id IS NULL) <> (employee_id IS NULL)),
    CONSTRAINT chk_contact_channel CHECK (NULLIF(TRIM(phone_number), '') IS NOT NULL OR NULLIF(TRIM(email), '') IS NOT NULL),
    CONSTRAINT fk_contact_client_id FOREIGN KEY (client_id) REFERENCES client (client_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_contact_employee_id FOREIGN KEY (employee_id) REFERENCES employee (employee_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Контакты';

CREATE TABLE supplier (
    supplier_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    legal_name VARCHAR(255) NOT NULL COMMENT 'Наименование юридического лица',
    tax_id CHAR(10) NOT NULL,
    registration_number CHAR(13) NOT NULL,
    tax_registration_code CHAR(9) NOT NULL,
    contact_person VARCHAR(200) NOT NULL COMMENT 'Контактное лицо',
    PRIMARY KEY (supplier_id),
    UNIQUE KEY uq_supplier_tax_id (tax_id),
    UNIQUE KEY uq_supplier_registration_number (registration_number)
) ENGINE=InnoDB COMMENT='Поставщик';

-- Реквизиты банка. Поставщик связывается с банком через расчётный счёт.
CREATE TABLE bank (
    bank_id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(200) NOT NULL,
    tax_id CHAR(10) NOT NULL,
    registration_number CHAR(13) NOT NULL,
    domestic_bank_code CHAR(9) NOT NULL,
    correspondent_account CHAR(20) NOT NULL,
    PRIMARY KEY (bank_id),
    UNIQUE KEY uq_bank_domestic_bank_code (domestic_bank_code),
    UNIQUE KEY uq_bank_tax_id (tax_id),
    UNIQUE KEY uq_bank_registration_number (registration_number)
) ENGINE=InnoDB;

CREATE TABLE supplier_bank_account (
    supplier_bank_account_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    supplier_id INT NOT NULL,
    bank_id INT NOT NULL,
    settlement_account CHAR(20) NOT NULL COMMENT 'Расчётный счёт поставщика',
    PRIMARY KEY (supplier_bank_account_id),
    UNIQUE KEY uq_account_at_bank (bank_id, settlement_account),
    CONSTRAINT fk_supplier_bank_account_supplier_id FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_account_bank FOREIGN KEY (bank_id) REFERENCES bank (bank_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Банковские реквизиты поставщика';

CREATE TABLE product (
    product_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    name VARCHAR(200) NOT NULL COMMENT 'Наименование',
    description TEXT COMMENT 'Описание',
    sku VARCHAR(64) NOT NULL COMMENT 'Артикул',
    barcode VARCHAR(32) DEFAULT NULL COMMENT 'Штрих-код, включая ведущие нули',
    max_discount_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    PRIMARY KEY (product_id),
    UNIQUE KEY uq_product_sku (sku),
    UNIQUE KEY uq_product_barcode (barcode),
    CONSTRAINT chk_product_sku CHECK (CHAR_LENGTH(TRIM(sku)) > 0),
    CONSTRAINT chk_product_discount_limit CHECK (max_discount_percent BETWEEN 0 AND 10)
) ENGINE=InnoDB COMMENT='Номенклатура';

CREATE TABLE supplier_product (
    supplier_id INT NOT NULL,
    product_id INT NOT NULL,
    PRIMARY KEY (supplier_id, product_id),
    KEY ix_supplier_product_product (product_id, supplier_id),
    CONSTRAINT fk_supplier_product_supplier_id FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id) ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_supplier_product_product_id FOREIGN KEY (product_id) REFERENCES product (product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Поставщик — номенклатура (M:N)';

CREATE TABLE product_price (
    product_price_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    product_id INT NOT NULL,
    price_date DATETIME NOT NULL COMMENT 'Дата начала действия цены',
    price DECIMAL(12,2) NOT NULL COMMENT 'Цена',
    PRIMARY KEY (product_price_id),
    UNIQUE KEY uq_product_price_date (product_id, price_date),
    CONSTRAINT chk_price_positive CHECK (price > 0),
    CONSTRAINT fk_product_price_product_id FOREIGN KEY (product_id) REFERENCES product (product_id) ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB COMMENT='Цена';

CREATE TABLE warehouse_type (
    warehouse_type_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    name VARCHAR(100) NOT NULL COMMENT 'Наименование вида',
    PRIMARY KEY (warehouse_type_id),
    UNIQUE KEY uq_warehouse_type_name (name)
) ENGINE=InnoDB COMMENT='Вид склада';

-- Касса эталона. Чек по-прежнему указывает на свою оплату.
CREATE TABLE cash_operation (
    cash_operation_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    operation_type TINYINT NOT NULL COMMENT '1 — оплата, 0 — выплата по возврату',
    amount DECIMAL(12,2) NOT NULL COMMENT 'Сумма',
    basis VARCHAR(255) NOT NULL COMMENT 'Основание',
    operation_date DATETIME NOT NULL COMMENT 'Дата',
    refund_receipt_id INT DEFAULT NULL COMMENT 'Исходный чек для кассовой выплаты',
    PRIMARY KEY (cash_operation_id),
    UNIQUE KEY uq_cash_refund_receipt (refund_receipt_id),
    CONSTRAINT chk_cash_type CHECK ((operation_type = 1 AND refund_receipt_id IS NULL) OR (operation_type = 0 AND refund_receipt_id IS NOT NULL)),
    CONSTRAINT chk_cash_amount CHECK (amount > 0)
) ENGINE=InnoDB COMMENT='Касса: операции по исходной модели';

CREATE TABLE receipt (
    receipt_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    employee_id INT NOT NULL,
    cash_operation_id INT NOT NULL,
    shop_id INT NOT NULL,
    created_at DATETIME NOT NULL COMMENT 'Дата создания чека',
    total_amount DECIMAL(12,2) NOT NULL COMMENT 'Сумма чека, сохранённая при оформлении',
    bonus_rate DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    period_close_run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL COMMENT 'Проведение, в которое вошёл чек',
    UNIQUE KEY uq_receipt_cash_operation (cash_operation_id),
    PRIMARY KEY (receipt_id),
    KEY ix_receipt_period (created_at, receipt_id),
    KEY ix_receipt_shop_period (shop_id, created_at, receipt_id),
    KEY ix_receipt_period_close_run (period_close_run_id),
    CONSTRAINT chk_receipt_total CHECK (total_amount > 0),
    CONSTRAINT chk_receipt_bonus_rate CHECK (bonus_rate BETWEEN 0 AND 100),
    CONSTRAINT fk_receipt_employee_id FOREIGN KEY (employee_id) REFERENCES employee (employee_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_receipt_shop_id FOREIGN KEY (shop_id) REFERENCES shop (shop_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_receipt_cash_operation_id FOREIGN KEY (cash_operation_id) REFERENCES cash_operation (cash_operation_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Чек';

-- Снимок цены и скидки хранится в строке. Один чек может содержать несколько товаров.
CREATE TABLE receipt_item (
    receipt_item_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    receipt_id INT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL COMMENT 'Количество по исходной модели',
    total_amount DECIMAL(12,2) NOT NULL COMMENT 'Итого по исходной модели',
    product_id INT NOT NULL,
    warehouse_type_id INT NOT NULL COMMENT 'Склад, выбранный для этой строки',
    catalog_unit_price DECIMAL(12,2) NOT NULL,
    discount_percent DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    PRIMARY KEY (receipt_item_id),
    KEY ix_receipt_item_receipt (receipt_id),
    KEY ix_receipt_item_product (product_id, receipt_id),
    CONSTRAINT chk_receipt_item_quantity CHECK (quantity > 0),
    CONSTRAINT chk_receipt_item_amounts CHECK (catalog_unit_price > 0 AND total_amount > 0),
    CONSTRAINT chk_receipt_item_discount CHECK (discount_percent BETWEEN 0 AND 10),
    CONSTRAINT fk_receipt_item_receipt_id FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_receipt_item_product FOREIGN KEY (product_id) REFERENCES product (product_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_receipt_item_warehouse FOREIGN KEY (warehouse_type_id) REFERENCES warehouse_type (warehouse_type_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Список товара в чеке';

-- Складские движения продажи и возврата относятся к отдельной строке чека.
CREATE TABLE stock_operation (
    stock_operation_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    product_id INT NOT NULL,
    shop_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    operation_type TINYINT NOT NULL COMMENT '0 — продажа, 1 — поставка, 2 — возврат, 3 — прочий расход',
    quantity DECIMAL(12,3) NOT NULL COMMENT 'Количество',
    operation_date DATETIME NOT NULL COMMENT 'Дата',
    receipt_item_id INT DEFAULT NULL,
    PRIMARY KEY (stock_operation_id),
    UNIQUE KEY uq_stock_line_type (receipt_item_id, operation_type),
    KEY ix_stock_position_date (product_id, shop_id, warehouse_type_id, operation_date),
    CONSTRAINT chk_stock_quantity CHECK (quantity > 0),
    CONSTRAINT chk_stock_type CHECK (operation_type IN (0, 1, 2, 3)),
    CONSTRAINT chk_stock_source CHECK ((operation_type IN (0, 2)) = (receipt_item_id IS NOT NULL)),
    CONSTRAINT fk_stock_operation_product_id FOREIGN KEY (product_id) REFERENCES product (product_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_stock_operation_shop_id FOREIGN KEY (shop_id) REFERENCES shop (shop_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_stock_operation_warehouse_type_id FOREIGN KEY (warehouse_type_id) REFERENCES warehouse_type (warehouse_type_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_stock_line FOREIGN KEY (receipt_item_id) REFERENCES receipt_item (receipt_item_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Склад: учёт складских операций';

-- Полный возврат однократен. Его идентификатор совпадает с исходным чеком.
CREATE TABLE sale_return (
    receipt_id INT NOT NULL,
    employee_id INT NOT NULL,
    reason VARCHAR(255) NOT NULL,
    PRIMARY KEY (receipt_id),
    CONSTRAINT chk_return_reason CHECK (CHAR_LENGTH(TRIM(reason)) > 0),
    CONSTRAINT fk_return_receipt FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_return_employee FOREIGN KEY (employee_id) REFERENCES employee (employee_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE bonus_operation (
    bonus_operation_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    client_id INT NOT NULL,
    receipt_id INT NOT NULL,
    operation_type TINYINT NOT NULL COMMENT '1 — начисление, 0 — сторно, 3 — поправка',
    amount DECIMAL(12,2) NOT NULL COMMENT 'Сумма бонусов',
    operation_date DATETIME NOT NULL COMMENT 'Дата операции',
    PRIMARY KEY (bonus_operation_id),
    UNIQUE KEY uq_bonus_receipt_type (receipt_id, operation_type),
    CONSTRAINT chk_bonus_type_amount CHECK ((operation_type IN (0, 1) AND amount > 0) OR (operation_type = 3 AND amount <> 0)),
    CONSTRAINT fk_bonus_operation_receipt_id FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_bonus_operation_client_id FOREIGN KEY (client_id) REFERENCES client (client_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB COMMENT='Бонусы';

-- Границы, режим и область одного запуска закрытия периода.
CREATE TABLE period_close (
    run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    period_start DATETIME NOT NULL,
    period_end DATETIME NOT NULL,
    shop_id INT DEFAULT NULL,
    region_id INT DEFAULT NULL,
    supplier_id INT DEFAULT NULL,
    mode VARCHAR(12) NOT NULL,
    closed_at DATETIME NOT NULL,
    PRIMARY KEY (run_id),
    CONSTRAINT chk_close_period CHECK (period_start <= period_end AND period_end <= closed_at),
    CONSTRAINT chk_close_mode CHECK (mode IN ('PREVIEW', 'POST')),
    CONSTRAINT fk_period_shop FOREIGN KEY (shop_id) REFERENCES shop (shop_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_period_region FOREIGN KEY (region_id) REFERENCES region (region_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_period_supplier FOREIGN KEY (supplier_id) REFERENCES supplier (supplier_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB;

CREATE TABLE audit_log (
    event_id BIGINT NOT NULL AUTO_INCREMENT,
    run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin DEFAULT NULL,
    event_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    receipt_id INT DEFAULT NULL,
    event_level VARCHAR(16) NOT NULL,
    event_code VARCHAR(48) NOT NULL,
    message_text TEXT NOT NULL,
    details JSON COMMENT 'Данные события, включая изменения сумм при проведении',
    PRIMARY KEY (event_id),
    KEY ix_log_run_event (run_id, event_id),
    CONSTRAINT chk_log_level CHECK (event_level IN ('INFO', 'WARN', 'ERROR')),
    CONSTRAINT chk_log_context CHECK (run_id IS NOT NULL OR receipt_id IS NOT NULL),
    CONSTRAINT fk_log_run FOREIGN KEY (run_id) REFERENCES period_close (run_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_log_receipt FOREIGN KEY (receipt_id) REFERENCES receipt (receipt_id) ON DELETE RESTRICT ON UPDATE RESTRICT
) ENGINE=InnoDB;

ALTER TABLE receipt
    ADD CONSTRAINT fk_receipt_period_close FOREIGN KEY (period_close_run_id)
    REFERENCES period_close (run_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- Цепочка оплата -> чек -> возврат замыкается только для выплаты.
-- Этот необязательный FK добавляется после создания всех трёх таблиц.
ALTER TABLE cash_operation
    ADD CONSTRAINT fk_cash_return FOREIGN KEY (refund_receipt_id)
    REFERENCES sale_return (receipt_id) ON DELETE RESTRICT ON UPDATE RESTRICT;

-- 06_logic.sql

-- Объекты Q1–Q3, P1–P3, возврат, продажа корзины и триггеры.
-- Установите после 04_schema.sql и перед 05_data.sql, чтобы T2 проверял и учебную историю.
SET NAMES utf8mb4;
USE wine_retail;

-- Q1. Основа запроса находится в эталонном файле 1.sql.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW `client_card_contacts` AS
SELECT
    CONCAT_WS(' ', c.surname, c.first_name, NULLIF(c.patronymic, '')) AS `client_name`,
    c.bonus_card_number AS `bonus_card_number`,
    DATE_FORMAT(c.birth_date, '%d.%m.%Y') AS `birth_date`,
    CASE c.gender
        WHEN 1 THEN 'Мужской'
        WHEN 2 THEN 'Женский'
        ELSE 'Не указан'
    END AS `gender`,
    ct.phone_number AS `phone_number`,
    ct.email AS `email`
FROM client AS c
LEFT JOIN contact AS ct ON ct.client_id = c.client_id
WHERE c.bonus_card_number IS NOT NULL
ORDER BY c.surname, c.first_name, c.patronymic, c.client_id;

-- Q2. Основа запроса находится в эталонном файле 2.sql.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW `shop_sales_summary` AS
WITH completed AS (
    SELECT r.* FROM receipt r
    WHERE NOT EXISTS (SELECT 1 FROM sale_return v WHERE v.receipt_id = r.receipt_id)
),
receipt_stats AS (
    SELECT
        s.shop_id,
        COUNT(r.receipt_id) AS receipt_count,
        SUM(r.total_amount) AS revenue,
        AVG(r.total_amount) AS average_receipt
    FROM shop AS s
    LEFT JOIN completed AS r ON r.shop_id = s.shop_id
    GROUP BY s.shop_id
    HAVING COUNT(r.receipt_id) > 0
),

item_stats AS (
    SELECT
        r.shop_id,
        SUM(ri.quantity) AS sold_qty
    FROM completed AS r
    JOIN receipt_item AS ri
        ON ri.receipt_id = r.receipt_id
    GROUP BY r.shop_id
),

network_total AS (
    SELECT SUM(total_amount) AS total
    FROM completed
)

SELECT
    s.shop_id AS `shop_id`,
    s.name AS `shop_name`,
    COALESCE(rs.receipt_count, 0) AS `receipt_count`,
    COALESCE(its.sold_qty, 0) AS `sold_quantity`,
    COALESCE(rs.revenue, 0) AS `shop_revenue`,
    ROUND(COALESCE(rs.average_receipt, 0), 2) AS `average_receipt`,
    COALESCE(nt.total, 0) AS `total_revenue`,
    ROUND(COALESCE(rs.revenue, 0) / NULLIF(nt.total, 0) * 100, 2) AS `revenue_share_percent`,
    RANK() OVER (
        ORDER BY COALESCE(rs.revenue, 0) DESC
    ) AS `revenue_rank`,
    CASE
        WHEN rs.receipt_count IS NULL THEN 'Нет продаж'
        WHEN RANK() OVER (ORDER BY COALESCE(rs.revenue, 0) DESC) <= 3
            THEN 'Топ-3 лидера'
        WHEN RANK() OVER (ORDER BY COALESCE(rs.revenue, 0) DESC) <= 10
            THEN 'Средний уровень'
        ELSE 'Низкий рейтинг'
    END AS `shop_category`
FROM shop AS s
LEFT JOIN receipt_stats AS rs
    ON rs.shop_id = s.shop_id
LEFT JOIN item_stats AS its
    ON its.shop_id = s.shop_id
CROSS JOIN network_total AS nt
ORDER BY COALESCE(rs.revenue, 0) DESC, s.shop_id;

-- Q3. Основа запроса находится в эталонном файле 3.sql.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW `product_sales_summary` AS
WITH sales AS (
    SELECT
        ri.product_id,
        SUM(ri.quantity) AS sold_qty,
        SUM(ri.total_amount) AS revenue,
        COUNT(DISTINCT ri.receipt_id) AS receipt_count
    FROM receipt_item AS ri
    WHERE NOT EXISTS (SELECT 1 FROM sale_return v WHERE v.receipt_id = ri.receipt_id)
    GROUP BY ri.product_id
),

suppliers AS (
    SELECT
        sp.product_id,
        COUNT(DISTINCT sp.supplier_id) AS supplier_count,
        GROUP_CONCAT(
            DISTINCT s.legal_name
            ORDER BY s.legal_name
            SEPARATOR ', '
        ) AS supplier_list
    FROM supplier_product AS sp
    JOIN supplier AS s ON s.supplier_id = sp.supplier_id
    GROUP BY sp.product_id
),

stock AS (
    SELECT
        so.product_id,
        SUM(
            CASE
                WHEN so.operation_type IN (1, 2) THEN so.quantity
                WHEN so.operation_type IN (0, 3) THEN -so.quantity
                ELSE 0
            END
        ) AS stock_qty
    FROM stock_operation AS so
    GROUP BY so.product_id
)

SELECT
    p.name AS `product_name`,
    p.sku AS `sku`,
    p.barcode AS `barcode`,

    (
        SELECT pp.price
        FROM product_price AS pp
        WHERE pp.product_id = p.product_id
          AND pp.price_date <= NOW()
        ORDER BY pp.price_date DESC, pp.product_price_id DESC
        LIMIT 1
    ) AS `current_price`,

    COALESCE(su.supplier_count, 0) AS `supplier_count`,
    COALESCE(su.supplier_list, 'Не указаны') AS `supplier_names`,
    COALESCE(st.stock_qty, 0) AS `stock_quantity`,
    COALESCE(sa.sold_qty, 0) AS `sold_quantity`,
    COALESCE(sa.revenue, 0) AS `total_revenue`,
    COALESCE(sa.receipt_count, 0) AS `receipt_count`,

    RANK() OVER (
        ORDER BY COALESCE(sa.revenue, 0) DESC
    ) AS `revenue_rank`,

    CASE
        WHEN COALESCE(sa.sold_qty, 0) > 10 THEN 'Высокий спрос'
        WHEN COALESCE(sa.sold_qty, 0) > 5 THEN 'Средний спрос'
        ELSE 'Низкий спрос'
    END AS `demand_status`,

    CASE
        WHEN COALESCE(st.stock_qty, 0) <= 0 THEN 'Нет в наличии'
        WHEN st.stock_qty <= 5 THEN 'Заканчивается'
        WHEN st.stock_qty >= 50 THEN 'Избыток'
        ELSE 'В наличии'
    END AS `stock_status`

FROM product AS p
LEFT JOIN sales AS sa ON sa.product_id = p.product_id
LEFT JOIN suppliers AS su ON su.product_id = p.product_id
LEFT JOIN stock AS st ON st.product_id = p.product_id
ORDER BY COALESCE(sa.revenue, 0) DESC, p.name;

-- Состав полного возврата следует из строк исходного чека и фактического прихода.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW sale_return_item AS
SELECT sr.receipt_id, ri.receipt_item_id, ri.product_id, so.stock_operation_id
FROM sale_return sr
JOIN receipt_item ri ON ri.receipt_id = sr.receipt_id
JOIN stock_operation so ON so.receipt_item_id = ri.receipt_item_id AND so.operation_type = 2;

-- Детализация проведённых чеков. Исходные суммы при расхождении берутся из журнала.
CREATE OR REPLACE SQL SECURITY INVOKER VIEW closed_sale_items AS
WITH posted_items AS (
    SELECT ri.receipt_item_id, ri.product_id, r.receipt_id, r.shop_id, r.created_at, ri.quantity,
           COALESCE(CAST(JSON_UNQUOTE(JSON_EXTRACT(e.details,
               CONCAT('$.changed_lines."', ri.receipt_item_id, '".before'))) AS DECIMAL(12,2)), ri.total_amount)
               AS recorded_line_amount,
           COALESCE(CAST(JSON_UNQUOTE(JSON_EXTRACT(e.details, '$.receipt_before')) AS DECIMAL(12,2)),
               r.total_amount) AS recorded_receipt_amount,
           COALESCE(CAST(JSON_UNQUOTE(JSON_EXTRACT(e.details, '$.cash_before')) AS DECIMAL(12,2)),
               r.total_amount) AS recorded_cash_amount,
           ri.total_amount AS calculated_line_amount, p.run_id, p.closed_at AS registered_at
    FROM receipt r
    JOIN period_close p ON p.run_id = r.period_close_run_id
    JOIN receipt_item ri ON ri.receipt_id = r.receipt_id
    LEFT JOIN audit_log e ON e.event_id = (
        SELECT MAX(a.event_id) FROM audit_log a
        WHERE a.run_id = p.run_id AND a.receipt_id = r.receipt_id
          AND a.event_code = 'RECEIPT_POSTED' AND a.details IS NOT NULL
    )
)
SELECT receipt_item_id, product_id, receipt_id, shop_id, created_at, quantity,
       recorded_line_amount, recorded_receipt_amount, recorded_cash_amount, calculated_line_amount,
       calculated_line_amount - recorded_line_amount AS amount_difference, run_id, registered_at
FROM posted_items;


-- P1. Сотрудники на выбранную дату, их численность и сумма окладов. Можно указать должность.
DROP PROCEDURE IF EXISTS sp_get_staff_roster;
DELIMITER //
CREATE PROCEDURE `sp_get_staff_roster`(
    IN  p_as_of_date               DATE,
    IN  p_job_position_id       INT,
    IN  p_active_only TINYINT,
    OUT p_employee_count        INT,
    OUT p_total_payroll        DECIMAL(12,2)
)
    READS SQL DATA
BEGIN
    DECLARE v_as_of_date DATE;
    DECLARE v_active_only TINYINT;

    SET v_as_of_date = COALESCE(p_as_of_date, CURDATE());
    SET v_active_only = COALESCE(p_active_only, 1);
    SET p_employee_count = 0;
    SET p_total_payroll = 0;

    IF v_as_of_date > CURDATE() THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Дата расписания не может быть в будущем';
    END IF;

    IF v_active_only NOT IN (0, 1) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Только работающие: допустимы 0, 1 или NULL';
    END IF;

    IF p_job_position_id IS NOT NULL AND
       NOT EXISTS (
           SELECT 1 FROM job_position jp
           WHERE jp.job_position_id = p_job_position_id
       ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Указанная должность не найдена';
    END IF;

    SELECT
        e.employee_id AS `employee_id`,
        CONCAT_WS(' ', e.surname, e.first_name, e.patronymic) AS `employee_name`,
        jp.name AS `job_title`,
        jp.salary AS `salary`,
        CASE e.gender
            WHEN 1 THEN 'Мужской'
            WHEN 2 THEN 'Женский'
            ELSE 'Не указан'
        END AS `gender`,
        e.employment_date AS `employment_date`,
        e.dismissal_date AS `dismissal_date`,
        GREATEST(0, TIMESTAMPDIFF(
            YEAR,
            e.employment_date,
            LEAST(v_as_of_date, COALESCE(e.dismissal_date, v_as_of_date))
        )) AS `years_of_service`,
        CASE
            WHEN e.employment_date > v_as_of_date THEN 'Ещё не принят'
            WHEN e.dismissal_date IS NOT NULL AND e.dismissal_date < v_as_of_date
                THEN 'Уволен'
            ELSE 'Работает'
        END AS `employment_status`
    FROM employee e
    JOIN job_position jp ON jp.job_position_id = e.job_position_id
    WHERE (p_job_position_id IS NULL OR e.job_position_id = p_job_position_id)
      AND (v_active_only = 0 OR (
          e.employment_date <= v_as_of_date
          AND (e.dismissal_date IS NULL OR e.dismissal_date >= v_as_of_date)
      ))
    ORDER BY jp.name, e.surname, e.first_name, e.employee_id;

    SELECT
        COUNT(*),
        COALESCE(SUM(jp.salary), 0)
    INTO p_employee_count, p_total_payroll
    FROM employee e
    JOIN job_position jp ON jp.job_position_id = e.job_position_id
    WHERE (p_job_position_id IS NULL OR e.job_position_id = p_job_position_id)
      AND (v_active_only = 0 OR (
          e.employment_date <= v_as_of_date
          AND (e.dismissal_date IS NULL OR e.dismissal_date >= v_as_of_date)
      ));
END//
DELIMITER ;


DELIMITER //

-- P2. Чек и все его строки проводятся одной транзакцией.
-- p_stock_after содержит остаток выбранного склада для вызова с одной строкой.
-- Для корзины с несколькими строками это значение NULL. Движения видны по номеру чека.
CREATE PROCEDURE sp_create_sale(
    IN p_shop_id INT, IN p_employee_id INT, IN p_items JSON,
    IN p_client_id INT, IN p_sold_at DATETIME, IN p_bonus_rate DECIMAL(5,2),
    OUT p_receipt_id INT, OUT p_total_amount DECIMAL(12,2),
    OUT p_stock_after DECIMAL(12,3), OUT p_bonus_earned DECIMAL(12,2)
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_sold_at DATETIME;
    DECLARE v_rate DECIMAL(5,2);
    DECLARE v_has_card BOOLEAN DEFAULT FALSE;
    DECLARE v_receipt_id, v_payment_id INT;
    DECLARE v_item_count, v_item_index INT;
    DECLARE v_item, v_product_json, v_warehouse_json, v_quantity_json, v_discount_json JSON;
    DECLARE v_has_discount, v_invalid_item BOOLEAN;
    DECLARE v_total DECIMAL(12,2);
    DECLARE v_bonus DECIMAL(12,2);
    DECLARE v_balance DECIMAL(12,3);
    DECLARE v_tx BOOLEAN DEFAULT FALSE;
    DECLARE v_temp BOOLEAN DEFAULT FALSE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        IF v_temp THEN DROP TEMPORARY TABLE tmp_wine_basket; END IF;
        RESIGNAL;
    END;

    SET p_receipt_id = NULL, p_total_amount = NULL, p_stock_after = NULL, p_bonus_earned = NULL;
    SET v_sold_at = COALESCE(p_sold_at, NOW()), v_rate = COALESCE(p_bonus_rate, 0);
    IF v_sold_at > NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Момент продажи не может быть в будущем';
    END IF;
    IF v_rate NOT BETWEEN 0 AND 100 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Процент бонусов должен быть от 0 до 100';
    END IF;

    IF COALESCE(JSON_VALID(p_items), 0) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте состав корзины, количество и процент скидки';
    END IF;
    SET v_item_count = JSON_LENGTH(p_items);
    IF JSON_TYPE(p_items) <> 'ARRAY' OR v_item_count = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте состав корзины, количество и процент скидки';
    END IF;

    -- Проверяем всю корзину до открытия транзакции и преобразования в типы строк чека.
    SET v_item_index = 0;
    WHILE v_item_index < v_item_count DO
        SET v_item = JSON_EXTRACT(p_items, CONCAT('$[', v_item_index, ']'));
        SET v_has_discount = JSON_CONTAINS_PATH(v_item, 'one', '$.discount_percent'),
            v_product_json = JSON_EXTRACT(v_item, '$.product_id'),
            v_warehouse_json = JSON_EXTRACT(v_item, '$.warehouse_type_id'),
            v_quantity_json = JSON_EXTRACT(v_item, '$.quantity'),
            v_discount_json = JSON_EXTRACT(v_item, '$.discount_percent');

        SELECT COUNT(*) INTO v_invalid_item
        FROM (
            SELECT CASE WHEN JSON_TYPE(v_product_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_product_json) AS DECIMAL(65,30)) END AS product_id,
                   CASE WHEN JSON_TYPE(v_warehouse_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_warehouse_json) AS DECIMAL(65,30)) END AS warehouse_type_id,
                   CASE WHEN JSON_TYPE(v_quantity_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_quantity_json) AS DECIMAL(65,30)) END AS quantity,
                   CASE WHEN JSON_TYPE(v_discount_json) IN ('INTEGER', 'DOUBLE', 'DECIMAL')
                        THEN CAST(JSON_UNQUOTE(v_discount_json) AS DECIMAL(65,30)) END AS discount_percent
        ) AS item
        WHERE COALESCE(JSON_TYPE(v_item), '') <> 'OBJECT' OR JSON_LENGTH(v_item) <> 3 + v_has_discount
           OR product_id IS NULL OR product_id NOT BETWEEN 1 AND 2147483647 OR product_id <> TRUNCATE(product_id, 0)
           OR warehouse_type_id IS NULL OR warehouse_type_id NOT BETWEEN 1 AND 2147483647
           OR warehouse_type_id <> TRUNCATE(warehouse_type_id, 0)
           OR quantity IS NULL OR quantity NOT BETWEEN 0.001 AND 999999999.999 OR quantity <> TRUNCATE(quantity, 3)
           OR (v_has_discount AND (discount_percent IS NULL OR discount_percent NOT BETWEEN 0 AND 10
                                   OR discount_percent <> TRUNCATE(discount_percent, 2)));
        IF v_invalid_item THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте состав корзины, количество и процент скидки';
        END IF;
        SET v_item_index = v_item_index + 1;
    END WHILE;

    -- SET TRANSACTION отклонит вызов внутри уже открытой транзакции.
    -- Это предохраняет транзакцию вызывающего от неявной фиксации.
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    SET v_tx = TRUE;

    IF NOT EXISTS (SELECT 1 FROM shop WHERE shop_id = p_shop_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Магазин не найден';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM employee
                   WHERE employee_id = p_employee_id AND employment_date <= DATE(v_sold_at)
                     AND (dismissal_date IS NULL OR dismissal_date >= DATE(v_sold_at))) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сотрудник не состоял в штате на дату продажи';
    END IF;
    IF p_client_id IS NOT NULL THEN
        BEGIN
            DECLARE EXIT HANDLER FOR NOT FOUND
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Клиент не найден';
            SELECT bonus_card_number IS NOT NULL INTO v_has_card
            FROM client WHERE client_id = p_client_id LOCK IN SHARE MODE;
        END;
    END IF;
    SET v_rate = IF(v_has_card, v_rate, 0);

    CREATE TEMPORARY TABLE tmp_wine_basket (
        seq INT NOT NULL PRIMARY KEY,
        product_id INT NOT NULL,
        warehouse_type_id INT NOT NULL,
        quantity DECIMAL(12,3) NOT NULL,
        discount_percent DECIMAL(5,2) NOT NULL,
        unit_price DECIMAL(12,2),
        line_total DECIMAL(12,2)
    ) ENGINE=InnoDB;
    SET v_temp = TRUE;

    SET v_item_index = 0;
    WHILE v_item_index < v_item_count DO
        SET v_item = JSON_EXTRACT(p_items, CONCAT('$[', v_item_index, ']'));
        INSERT INTO tmp_wine_basket (seq, product_id, warehouse_type_id, quantity, discount_percent)
        VALUES (v_item_index + 1,
                CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.product_id')) AS DECIMAL(10,0)),
                CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.warehouse_type_id')) AS DECIMAL(10,0)),
                CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.quantity')) AS DECIMAL(12,3)),
                COALESCE(CAST(JSON_UNQUOTE(JSON_EXTRACT(v_item, '$.discount_percent')) AS DECIMAL(5,2)), 0));
        SET v_item_index = v_item_index + 1;
    END WHILE;

    -- До чтения прайса и вставки строк захватываем исключительные блокировки
    -- товаров в порядке PK. Иначе две кассы могут одновременно повышать S-блокировку до X.
    BEGIN
        DECLARE v_done BOOLEAN DEFAULT FALSE;
        DECLARE v_product, v_locked_product INT;
        DECLARE products CURSOR FOR
            SELECT DISTINCT product_id FROM tmp_wine_basket ORDER BY product_id;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

        OPEN products;
        lock_products: LOOP
            FETCH products INTO v_product;
            IF v_done THEN LEAVE lock_products; END IF;
            BEGIN
                DECLARE EXIT HANDLER FOR NOT FOUND
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Номенклатура не найдена';
                SELECT product_id INTO v_locked_product FROM product WHERE product_id = v_product FOR UPDATE;
            END;
        END LOOP;
        CLOSE products;
    END;
    UPDATE tmp_wine_basket b SET unit_price = (
        SELECT pp.price FROM product_price pp
        WHERE pp.product_id = b.product_id AND pp.price_date <= v_sold_at
        ORDER BY pp.price_date DESC LIMIT 1
    );
    IF EXISTS (SELECT 1 FROM tmp_wine_basket b LEFT JOIN warehouse_type w USING (warehouse_type_id)
               WHERE w.warehouse_type_id IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Вид склада не найден';
    END IF;
    IF EXISTS (SELECT 1 FROM tmp_wine_basket WHERE unit_price IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'На момент продажи цена не установлена';
    END IF;

    UPDATE tmp_wine_basket SET line_total = ROUND(unit_price * quantity * (100 - discount_percent) / 100, 2);
    IF EXISTS (SELECT 1 FROM tmp_wine_basket WHERE line_total <= 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'После округления сумма строки должна быть положительной';
    END IF;
    SELECT SUM(line_total) INTO v_total FROM tmp_wine_basket;
    SET v_bonus = ROUND(v_total * v_rate / 100, 2);

    INSERT INTO cash_operation (operation_type, amount, basis, operation_date)
    VALUES (1, v_total, CONCAT('Оплата продажи в магазине №', p_shop_id), v_sold_at);
    SET v_payment_id = LAST_INSERT_ID();

    INSERT INTO receipt (employee_id, cash_operation_id, shop_id, created_at, total_amount, bonus_rate)
    VALUES (p_employee_id, v_payment_id, p_shop_id, v_sold_at, v_total, v_rate);
    SET v_receipt_id = LAST_INSERT_ID();

    -- T2 проверяет доступный остаток под уже захваченной блокировкой товара.
    BEGIN
        DECLARE v_done BOOLEAN DEFAULT FALSE;
        DECLARE v_product, v_warehouse, v_line_id INT;
        DECLARE v_quantity DECIMAL(12,3);
        DECLARE v_discount DECIMAL(5,2);
        DECLARE v_price, v_line_total DECIMAL(12,2);
        DECLARE basket CURSOR FOR
            SELECT product_id, warehouse_type_id, quantity, discount_percent, unit_price, line_total
            FROM tmp_wine_basket ORDER BY product_id, warehouse_type_id, seq;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

        OPEN basket;
        write_lines: LOOP
            FETCH basket INTO v_product, v_warehouse, v_quantity, v_discount, v_price, v_line_total;
            IF v_done THEN LEAVE write_lines; END IF;

            INSERT INTO receipt_item
                (receipt_id, product_id, warehouse_type_id, quantity, catalog_unit_price, discount_percent, total_amount)
            VALUES (v_receipt_id, v_product, v_warehouse, v_quantity, v_price, v_discount, v_line_total);
            SET v_line_id = LAST_INSERT_ID();

            INSERT INTO stock_operation
                (product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
            VALUES (v_product, p_shop_id, v_warehouse, v_line_id, 0, v_quantity, v_sold_at);
        END LOOP;
        CLOSE basket;

        IF v_item_count = 1 THEN
            SELECT SUM(CASE WHEN operation_type IN (1, 2) THEN quantity ELSE -quantity END)
            INTO v_balance
            FROM stock_operation
            WHERE product_id = v_product AND shop_id = p_shop_id AND warehouse_type_id = v_warehouse
            LOCK IN SHARE MODE;
        END IF;
    END;

    IF v_bonus > 0 THEN
        INSERT INTO bonus_operation (client_id, receipt_id, operation_type, amount, operation_date)
        VALUES (p_client_id, v_receipt_id, 1, v_bonus, v_sold_at);
    END IF;

    DROP TEMPORARY TABLE tmp_wine_basket;
    SET v_temp = FALSE;
    COMMIT;
    SET v_tx = FALSE;
    SET p_receipt_id = v_receipt_id, p_total_amount = v_total, p_stock_after = v_balance,
        p_bonus_earned = v_bonus;
END//

-- Совместимые вызовы P2 для продажи одного товара со скидкой или за полную цену.
CREATE PROCEDURE sp_sell_discounted_item(
    IN p_shop_id INT, IN p_employee_id INT, IN p_product_id INT, IN p_warehouse_type_id INT,
    IN p_quantity DECIMAL(12,3), IN p_client_id INT, IN p_sold_at DATETIME,
    IN p_bonus_rate DECIMAL(5,2), IN p_discount_percent DECIMAL(7,4),
    OUT p_receipt_id INT, OUT p_total_amount DECIMAL(12,2),
    OUT p_stock_after DECIMAL(12,3), OUT p_bonus_earned DECIMAL(12,2)
)
MODIFIES SQL DATA
BEGIN
    IF p_discount_percent IS NULL OR p_discount_percent NOT BETWEEN 0 AND 10 OR p_discount_percent <> ROUND(p_discount_percent, 2) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Некорректный процент скидки';
    END IF;
    -- Явные преобразования сохраняют числовые типы параметров в JSON.
    CALL sp_create_sale(p_shop_id, p_employee_id,
        JSON_ARRAY(JSON_OBJECT('product_id', CAST(p_product_id AS SIGNED),
            'warehouse_type_id', CAST(p_warehouse_type_id AS SIGNED),
            'quantity', CAST(p_quantity AS DECIMAL(12,3)),
            'discount_percent', CAST(p_discount_percent AS DECIMAL(5,2)))),
        p_client_id, p_sold_at, p_bonus_rate, p_receipt_id, p_total_amount, p_stock_after, p_bonus_earned);
END//

CREATE PROCEDURE sp_sell_item(
    IN p_shop_id INT, IN p_employee_id INT, IN p_product_id INT, IN p_warehouse_type_id INT,
    IN p_quantity DECIMAL(12,3), IN p_client_id INT, IN p_sold_at DATETIME,
    IN p_bonus_rate DECIMAL(5,2), OUT p_receipt_id INT, OUT p_total_amount DECIMAL(12,2),
    OUT p_stock_after DECIMAL(12,3), OUT p_bonus_earned DECIMAL(12,2)
)
MODIFIES SQL DATA
BEGIN
    CALL sp_sell_discounted_item(p_shop_id, p_employee_id, p_product_id, p_warehouse_type_id,
        p_quantity, p_client_id, p_sold_at, p_bonus_rate, 0,
        p_receipt_id, p_total_amount, p_stock_after, p_bonus_earned);
END//

-- Полный возврат. Блокировка чека общая для возврата, исправления суммы и закрытия периода.
CREATE PROCEDURE sp_refund_sale(
    IN p_receipt_id INT, IN p_employee_id INT, IN p_returned_at DATETIME, IN p_reason TEXT,
    OUT p_refund_cash_id INT, OUT p_refund_amount DECIMAL(12,2)
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_returned_at, v_sold_at, v_paid_at DATETIME;
    DECLARE v_receipt_total, v_paid, v_bonus DECIMAL(12,2);
    DECLARE v_lines_total DECIMAL(24,2);
    DECLARE v_shop, v_cash_id, v_payment_id, v_bonus_client INT;
    DECLARE v_tx BOOLEAN DEFAULT FALSE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        RESIGNAL;
    END;

    SET p_refund_cash_id = NULL, p_refund_amount = NULL, v_returned_at = COALESCE(p_returned_at, NOW());
    IF p_reason IS NULL OR CHAR_LENGTH(TRIM(p_reason)) NOT BETWEEN 1 AND 255 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Укажите основание возврата (1–255 знаков)';
    END IF;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    SET v_tx = TRUE;

    BEGIN
        DECLARE EXIT HANDLER FOR NOT FOUND
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек не найден';
        SELECT created_at, total_amount, shop_id, cash_operation_id INTO v_sold_at, v_receipt_total, v_shop, v_payment_id
        FROM receipt WHERE receipt_id = p_receipt_id FOR UPDATE;
    END;
    IF v_returned_at < v_sold_at OR v_returned_at > NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Дата возврата вне допустимого интервала';
    END IF;
    IF EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = p_receipt_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'По этому чеку уже проведён возврат';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM employee
                   WHERE employee_id = p_employee_id AND employment_date <= DATE(v_returned_at)
                     AND (dismissal_date IS NULL OR dismissal_date >= DATE(v_returned_at))) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сотрудник не состоял в штате на дату возврата';
    END IF;

    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_paid = NULL;
        SELECT amount, operation_date INTO v_paid, v_paid_at
        FROM cash_operation WHERE cash_operation_id = v_payment_id AND operation_type = 1 FOR UPDATE;
    END;
    SELECT SUM(total_amount) INTO v_lines_total FROM receipt_item WHERE receipt_id = p_receipt_id;
    IF v_paid IS NULL OR v_paid <> v_receipt_total OR v_paid_at NOT BETWEEN v_sold_at AND v_returned_at
       OR v_lines_total IS NULL OR v_receipt_total <> v_lines_total THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'До возврата требуется сверить чек и оплату';
    END IF;
    IF EXISTS (
        SELECT 1 FROM receipt_item ri
        LEFT JOIN stock_operation so ON so.receipt_item_id = ri.receipt_item_id AND so.operation_type = 0
        WHERE ri.receipt_id = p_receipt_id
          AND (so.stock_operation_id IS NULL OR so.quantity <> ri.quantity OR so.operation_date > v_returned_at)
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'До возврата требуется сверить списания по всем строкам';
    END IF;

    SELECT COALESCE(SUM(amount), 0), MAX(client_id) INTO v_bonus, v_bonus_client
    FROM bonus_operation WHERE receipt_id = p_receipt_id AND operation_type IN (1, 3);
    IF v_bonus < 0 OR EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id = p_receipt_id AND operation_type = 0) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'До возврата требуется сверить бонусы по чеку';
    END IF;

    INSERT INTO sale_return (receipt_id, employee_id, reason) VALUES (p_receipt_id, p_employee_id, TRIM(p_reason));
    INSERT INTO cash_operation (refund_receipt_id, operation_type, amount, basis, operation_date)
    VALUES (p_receipt_id, 0, v_paid, CONCAT('Возврат по чеку №', p_receipt_id), v_returned_at);
    SET v_cash_id = LAST_INSERT_ID();

    INSERT INTO stock_operation
        (product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
    SELECT ri.product_id, v_shop, ri.warehouse_type_id, ri.receipt_item_id, 2, ri.quantity, v_returned_at
    FROM receipt_item ri WHERE ri.receipt_id = p_receipt_id
    ORDER BY ri.product_id, ri.warehouse_type_id, ri.receipt_item_id;

    IF v_bonus > 0 THEN
        INSERT INTO bonus_operation (client_id, receipt_id, operation_type, amount, operation_date)
        VALUES (v_bonus_client, p_receipt_id, 0, v_bonus, v_returned_at);
    END IF;
    COMMIT;
    SET v_tx = FALSE, p_refund_cash_id = v_cash_id, p_refund_amount = v_paid;
END//

DELIMITER ;


DELIMITER //

-- P3. Расчёт регистрирует диагностику. Проведение также исправляет суммы и
-- восстанавливает недостающие записи, для которых известно точное основание.
CREATE PROCEDURE sp_close_period(
    IN p_period_start DATETIME, IN p_period_end DATETIME,
    IN p_shop_id INT, IN p_region_id INT, IN p_supplier_id INT, IN p_mode VARCHAR(12),
    OUT p_receipt_count INT, OUT p_item_count INT, OUT p_sales_amount DECIMAL(12,2),
    OUT p_adjustment_amount DECIMAL(12,2), OUT p_error_count INT, OUT p_warning_count INT
)
MODIFIES SQL DATA
BEGIN
    DECLARE v_mode VARCHAR(12);
    DECLARE v_run_id CHAR(36);
    DECLARE v_tx, v_temp BOOLEAN DEFAULT FALSE;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_tx THEN ROLLBACK; END IF;
        IF v_temp THEN DROP TEMPORARY TABLE tmp_wine_closing_lines; END IF;
        RESIGNAL;
    END;

    SET p_receipt_count = 0, p_item_count = 0, p_sales_amount = 0, p_adjustment_amount = 0,
        p_error_count = 0, p_warning_count = 0;
    SET v_mode = UPPER(TRIM(COALESCE(p_mode, 'PREVIEW'))), v_run_id = UUID();

    IF p_period_start IS NULL OR p_period_end IS NULL
       OR p_period_start > p_period_end OR p_period_end > NOW()
       OR p_period_end > p_period_start + INTERVAL 366 DAY THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Недопустимые границы отчётного периода';
    END IF;
    IF v_mode NOT IN ('PREVIEW', 'POST') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Режим должен быть PREVIEW или POST';
    END IF;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    SET v_tx = TRUE;

    IF p_shop_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM shop WHERE shop_id = p_shop_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Магазин не найден';
    END IF;
    IF p_region_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM region WHERE region_id = p_region_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Регион не найден';
    END IF;
    IF p_supplier_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM supplier WHERE supplier_id = p_supplier_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Поставщик не найден';
    END IF;

    CREATE TEMPORARY TABLE tmp_wine_closing_lines (
        receipt_item_id INT NOT NULL PRIMARY KEY,
        receipt_id INT NOT NULL,
        product_id INT NOT NULL,
        shop_id INT NOT NULL,
        warehouse_type_id INT NOT NULL,
        created_at DATETIME NOT NULL,
        quantity DECIMAL(12,3) NOT NULL,
        recorded_line_amount DECIMAL(12,2) NOT NULL,
        recorded_receipt_amount DECIMAL(12,2) NOT NULL,
        recorded_cash_amount DECIMAL(12,2) NOT NULL,
        calculated_line_amount DECIMAL(24,2) NOT NULL,
        missing_stock BOOLEAN NOT NULL,
        KEY ix_tmp_closing_receipt (receipt_id)
    ) ENGINE=InnoDB;
    SET v_temp = TRUE;

    INSERT INTO period_close (run_id, period_start, period_end, shop_id, region_id, supplier_id, mode, closed_at)
    VALUES (v_run_id, p_period_start, p_period_end, p_shop_id, p_region_id, p_supplier_id, v_mode, NOW());
    INSERT INTO audit_log (run_id, event_level, event_code, message_text)
    VALUES (v_run_id, 'INFO', 'START', CONCAT('Начато закрытие в режиме ', v_mode));

    BEGIN
        DECLARE v_done BOOLEAN DEFAULT FALSE;
        DECLARE v_receipt_id, v_payment_id, v_bonus_client INT;
        DECLARE v_previous_run_id CHAR(36);
        DECLARE v_created_at, v_cash_date DATETIME;
        DECLARE v_rate DECIMAL(5,2);
        DECLARE v_old_receipt, v_old_cash DECIMAL(12,2);
        DECLARE v_total, v_diff, v_bonus_delta, v_recorded_bonus DECIMAL(24,2);
        DECLARE v_count, v_missing, v_warnings INT;
        DECLARE v_error VARCHAR(128);
        DECLARE v_audit_details JSON;
        DECLARE receipts CURSOR FOR
            SELECT r.receipt_id
            FROM receipt r
            WHERE r.created_at BETWEEN p_period_start AND p_period_end
              AND (p_shop_id IS NULL OR r.shop_id = p_shop_id)
              AND NOT EXISTS (SELECT 1 FROM sale_return sr WHERE sr.receipt_id = r.receipt_id)
              AND (p_region_id IS NULL OR EXISTS (
                  SELECT 1 FROM shop s
                  JOIN apartment a ON a.apartment_id = s.apartment_id
                  JOIN house h ON h.house_id = a.house_id
                  JOIN street st ON st.street_id = h.street_id
                  JOIN settlement n ON n.settlement_id = st.settlement_id
                  WHERE s.shop_id = r.shop_id AND n.region_id = p_region_id
              ))
              AND (p_supplier_id IS NULL OR EXISTS (
                  SELECT 1 FROM receipt_item ri
                  JOIN supplier_product sp ON sp.product_id = ri.product_id
                  WHERE ri.receipt_id = r.receipt_id AND sp.supplier_id = p_supplier_id
              ))
            ORDER BY r.receipt_id;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = TRUE;

        OPEN receipts;
        close_receipts: LOOP
            FETCH receipts INTO v_receipt_id;
            IF v_done THEN LEAVE close_receipts; END IF;

            SET v_created_at = NULL;
            BEGIN
                DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_created_at = NULL;
                SELECT created_at, total_amount, bonus_rate, cash_operation_id, period_close_run_id
                INTO v_created_at, v_old_receipt, v_rate, v_payment_id, v_previous_run_id
                FROM receipt WHERE receipt_id = v_receipt_id FOR UPDATE;
            END;
            IF v_created_at IS NULL OR EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = v_receipt_id) THEN
                ITERATE close_receipts;
            END IF;
            IF v_previous_run_id IS NOT NULL THEN
                INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
                VALUES (v_run_id, v_receipt_id, 'WARN', 'ALREADY_REGISTERED', 'Чек уже проведён в другом закрытии');
                SET p_warning_count = p_warning_count + 1;
                ITERATE close_receipts;
            END IF;

            SAVEPOINT current_receipt;
            BEGIN
                -- Бизнес-ошибка отменяет один чек. Неожиданная ошибка откатывает всё закрытие.
                DECLARE EXIT HANDLER FOR SQLSTATE '45000'
                BEGIN
                    GET DIAGNOSTICS CONDITION 1 v_error = MESSAGE_TEXT;
                    ROLLBACK TO SAVEPOINT current_receipt;
                    INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
                    VALUES (v_run_id, v_receipt_id, 'ERROR', 'RECEIPT_REJECTED', v_error);
                    SET p_error_count = p_error_count + 1;
                END;

                SET v_old_cash = NULL, v_warnings = 0, v_audit_details = NULL;
                BEGIN
                    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_old_cash = NULL;
                    SELECT amount, operation_date INTO v_old_cash, v_cash_date
                    FROM cash_operation WHERE cash_operation_id = v_payment_id AND operation_type = 1 FOR UPDATE;
                END;
                IF v_old_cash IS NULL OR v_cash_date < v_created_at OR v_cash_date > p_period_end THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Не найдена оплата чека в границах периода';
                END IF;
                IF NOT EXISTS (
                    SELECT 1 FROM receipt r JOIN employee e ON e.employee_id = r.employee_id
                    WHERE r.receipt_id = v_receipt_id AND e.employment_date <= DATE(r.created_at)
                      AND (e.dismissal_date IS NULL OR e.dismissal_date >= DATE(r.created_at))
                ) THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Кассир не состоял в штате на дату чека';
                END IF;
                IF EXISTS (
                    SELECT 1 FROM stock_operation so JOIN receipt_item ri ON ri.receipt_item_id = so.receipt_item_id
                    JOIN receipt r ON r.receipt_id = ri.receipt_id
                    WHERE ri.receipt_id = v_receipt_id AND so.operation_type = 0
                      AND (so.quantity <> ri.quantity OR so.shop_id <> r.shop_id OR so.product_id <> ri.product_id
                           OR so.warehouse_type_id <> ri.warehouse_type_id OR so.operation_date < v_created_at)
                ) THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Расход по строке требует ручной сверки';
                END IF;

                INSERT INTO tmp_wine_closing_lines
                SELECT ri.receipt_item_id, ri.receipt_id, ri.product_id, r.shop_id, ri.warehouse_type_id,
                       r.created_at, ri.quantity, ri.total_amount, v_old_receipt, v_old_cash,
                       ROUND(ri.quantity * ri.catalog_unit_price * (100 - ri.discount_percent) / 100, 2),
                       so.stock_operation_id IS NULL
                FROM receipt_item ri JOIN receipt r ON r.receipt_id = ri.receipt_id
                LEFT JOIN stock_operation so ON so.receipt_item_id = ri.receipt_item_id AND so.operation_type = 0
                WHERE ri.receipt_id = v_receipt_id;

                SELECT COUNT(*), SUM(calculated_line_amount), SUM(missing_stock),
                       SUM(ABS(calculated_line_amount - recorded_line_amount))
                INTO v_count, v_total, v_missing, v_diff
                FROM tmp_wine_closing_lines WHERE receipt_id = v_receipt_id;
                IF v_count = 0 OR EXISTS (SELECT 1 FROM tmp_wine_closing_lines
                    WHERE receipt_id = v_receipt_id AND calculated_line_amount <= 0) THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек не содержит корректных товарных строк';
                END IF;
                SET v_diff = v_diff + ABS(v_total - v_old_receipt) + ABS(v_total - v_old_cash);

                IF EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id = v_receipt_id AND operation_type = 0) THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Найдено сторно бонусов без возврата';
                END IF;
                SELECT COALESCE(SUM(amount), 0), MAX(client_id) INTO v_recorded_bonus, v_bonus_client
                FROM bonus_operation WHERE receipt_id = v_receipt_id AND operation_type IN (1, 3);
                SET v_bonus_delta = ROUND(v_total * v_rate / 100, 2) - v_recorded_bonus;
                IF v_bonus_delta <> 0 AND v_bonus_client IS NULL THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Для поправки бонусов требуется исходное начисление с владельцем карты';
                END IF;
                IF v_bonus_delta <> 0 AND EXISTS (SELECT 1 FROM bonus_operation
                    WHERE receipt_id = v_receipt_id AND operation_type = 3) THEN
                    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Ранее изменённое начисление требует ручной сверки';
                END IF;

                IF v_diff > 0 THEN
                    INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
                    VALUES (v_run_id, v_receipt_id, 'WARN', 'AMOUNT_DIFFERENCE',
                            CONCAT('Отклонения строк, чека и оплаты в сумме ', v_diff, ' руб.'));
                    SET v_warnings = v_warnings + 1;
                END IF;
                IF v_missing > 0 THEN
                    INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
                    VALUES (v_run_id, v_receipt_id, 'WARN', 'MISSING_STOCK',
                            CONCAT('Число строк без товарного расхода: ', v_missing));
                    SET v_warnings = v_warnings + 1;
                END IF;
                IF v_bonus_delta <> 0 THEN
                    INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text)
                    VALUES (v_run_id, v_receipt_id, 'WARN', 'BONUS_DIFFERENCE',
                            CONCAT('Отклонение от бонусов по зафиксированной ставке: ', v_bonus_delta));
                    SET v_warnings = v_warnings + 1;
                END IF;

                IF v_mode = 'POST' THEN
                    IF v_missing > 0 THEN
                        INSERT INTO stock_operation
                            (product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
                        SELECT product_id, shop_id, warehouse_type_id, receipt_item_id, 0, quantity, NOW()
                        FROM tmp_wine_closing_lines WHERE receipt_id = v_receipt_id AND missing_stock
                        ORDER BY product_id, warehouse_type_id, receipt_item_id;
                    END IF;

                    UPDATE receipt_item ri JOIN tmp_wine_closing_lines l ON l.receipt_item_id = ri.receipt_item_id
                    SET ri.total_amount = l.calculated_line_amount
                    WHERE l.receipt_id = v_receipt_id AND ri.total_amount <> l.calculated_line_amount;

                    IF v_old_receipt <> v_total THEN
                        UPDATE receipt SET total_amount = v_total WHERE receipt_id = v_receipt_id;
                    END IF;
                    -- T3 уже синхронизировал кассу, если исходные суммы совпадали.
                    -- При расхождении кассовую сумму изменяет только проведение.
                    IF v_old_cash <> v_old_receipt AND v_old_cash <> v_total THEN
                        UPDATE cash_operation SET amount = v_total
                        WHERE cash_operation_id = v_payment_id AND operation_type = 1;
                    END IF;
                    IF v_bonus_delta <> 0 THEN
                        INSERT INTO bonus_operation (client_id, receipt_id, operation_type, amount, operation_date)
                        VALUES (v_bonus_client, v_receipt_id, 3, v_bonus_delta, NOW());
                    END IF;

                    -- Храним историю только фактических изменений сумм.
                    IF v_diff > 0 THEN
                        BEGIN
                            DECLARE v_changes_done BOOLEAN DEFAULT FALSE;
                            DECLARE v_changed_item_id INT;
                            DECLARE v_before DECIMAL(12,2);
                            DECLARE v_after DECIMAL(24,2);
                            DECLARE changed_items CURSOR FOR
                                SELECT receipt_item_id, recorded_line_amount, calculated_line_amount
                                FROM tmp_wine_closing_lines
                                WHERE receipt_id = v_receipt_id AND recorded_line_amount <> calculated_line_amount
                                ORDER BY receipt_item_id;
                            DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_changes_done = TRUE;

                            SET v_audit_details = JSON_OBJECT(
                                'receipt_before', CAST(v_old_receipt AS DECIMAL(12,2)),
                                'cash_before', CAST(v_old_cash AS DECIMAL(12,2)),
                                'posted_total', CAST(v_total AS DECIMAL(24,2)), 'changed_lines', JSON_OBJECT());
                            OPEN changed_items;
                            audit_changes: LOOP
                                FETCH changed_items INTO v_changed_item_id, v_before, v_after;
                                IF v_changes_done THEN LEAVE audit_changes; END IF;
                                SET v_audit_details = JSON_SET(v_audit_details,
                                    CONCAT('$.changed_lines."', v_changed_item_id, '"'),
                                    JSON_OBJECT('before', CAST(v_before AS DECIMAL(12,2)),
                                                'after', CAST(v_after AS DECIMAL(24,2))));
                            END LOOP;
                            CLOSE changed_items;
                        END;
                    END IF;
                    UPDATE receipt SET period_close_run_id = v_run_id WHERE receipt_id = v_receipt_id;
                END IF;

                INSERT INTO audit_log (run_id, receipt_id, event_level, event_code, message_text, details)
                VALUES (v_run_id, v_receipt_id, 'INFO',
                        IF(v_mode = 'POST', 'RECEIPT_POSTED', 'RECEIPT_CALCULATED'),
                        CONCAT('Строк: ', v_count, ', сумма: ', v_total), v_audit_details);
                SET p_receipt_count = p_receipt_count + 1, p_item_count = p_item_count + v_count,
                    p_sales_amount = p_sales_amount + v_total, p_adjustment_amount = p_adjustment_amount + v_diff,
                    p_warning_count = p_warning_count + v_warnings;
            END;
            RELEASE SAVEPOINT current_receipt;
        END LOOP;
        CLOSE receipts;
    END;

    INSERT INTO audit_log (run_id, event_level, event_code, message_text)
    VALUES (v_run_id, 'INFO', 'FINISH',
            CONCAT('Чеков: ', p_receipt_count, ', строк: ', p_item_count,
                   ', ошибок: ', p_error_count, ', предупреждений: ', p_warning_count));

    SELECT l.receipt_id AS `receipt_id`, l.receipt_item_id AS `receipt_item_id`, l.created_at AS `sold_at`,
           s.name AS `shop_name`, p.sku AS `sku`, p.name AS `product_name`, l.quantity AS `quantity`,
           l.recorded_line_amount AS `recorded_line_amount`, l.calculated_line_amount AS `calculated_line_amount`,
           l.calculated_line_amount - l.recorded_line_amount AS `amount_difference`,
           l.recorded_receipt_amount AS `recorded_receipt_amount`, l.recorded_cash_amount AS `recorded_cash_amount`
    FROM tmp_wine_closing_lines l JOIN shop s ON s.shop_id = l.shop_id JOIN product p ON p.product_id = l.product_id
    ORDER BY l.created_at, l.receipt_id, l.receipt_item_id;

    WITH per_shop AS (
        SELECT shop_id, COUNT(DISTINCT receipt_id) AS receipt_count, SUM(calculated_line_amount) AS revenue
        FROM tmp_wine_closing_lines GROUP BY shop_id
    )
    SELECT s.shop_id AS `shop_id`, s.name AS `shop_name`,
           CONCAT_WS(', ', rg.name, n.name, st.name, CONCAT('д. ', h.number), CONCAT('пом. ', a.number)) AS `address`,
           q.receipt_count AS `receipt_count`, q.revenue AS `revenue`,
           ROUND(100 * q.revenue / NULLIF(SUM(q.revenue) OVER (), 0), 2) AS `revenue_share_percent`,
           RANK() OVER (ORDER BY q.revenue DESC) AS `revenue_rank`
    FROM per_shop q
    JOIN shop s ON s.shop_id = q.shop_id JOIN apartment a ON a.apartment_id = s.apartment_id
    JOIN house h ON h.house_id = a.house_id JOIN street st ON st.street_id = h.street_id
    JOIN settlement n ON n.settlement_id = st.settlement_id JOIN region rg ON rg.region_id = n.region_id
    ORDER BY q.revenue DESC, q.shop_id;

    -- Группы ABC с границами 80% и 95% и стабильным порядком при равной выручке.
    WITH per_product AS (
        SELECT product_id, SUM(calculated_line_amount) AS revenue FROM tmp_wine_closing_lines GROUP BY product_id
    ), ranked AS (
        SELECT product_id, revenue, SUM(revenue) OVER () AS network_revenue,
               SUM(revenue) OVER (ORDER BY revenue DESC, product_id ROWS UNBOUNDED PRECEDING) AS cumulative_revenue,
               RANK() OVER (ORDER BY revenue DESC) AS place
        FROM per_product
    )
    SELECT p.product_id AS `product_id`, p.name AS `product_name`, p.sku AS `sku`, q.revenue AS `revenue`,
           ROUND(100 * q.revenue / NULLIF(q.network_revenue, 0), 2) AS `revenue_share_percent`,
           ROUND(100 * q.cumulative_revenue / NULLIF(q.network_revenue, 0), 2) AS `cumulative_share_percent`,
           CASE WHEN q.cumulative_revenue - q.revenue < q.network_revenue * 0.80 THEN 'A'
                WHEN q.cumulative_revenue - q.revenue < q.network_revenue * 0.95 THEN 'B' ELSE 'C' END AS `abc_class`,
           q.place AS `revenue_rank`
    FROM ranked q JOIN product p ON p.product_id = q.product_id
    ORDER BY q.revenue DESC, p.product_id;

    SELECT event_id AS `event_id`, event_time AS `event_time`, receipt_id AS `receipt_id`, event_level AS `event_level`,
           event_code AS `event_code`, message_text AS `message_text`
    FROM audit_log WHERE run_id = v_run_id ORDER BY event_id;

    DROP TEMPORARY TABLE tmp_wine_closing_lines;
    SET v_temp = FALSE;
    COMMIT;
    SET v_tx = FALSE;
END//

DELIMITER ;


DELIMITER //

-- T1. Нормализация артикулов и штрихкодов. Ведущие нули сохраняются.
CREATE TRIGGER trg_product_normalize_bi BEFORE INSERT ON product
FOR EACH ROW
BEGIN
    SET NEW.sku = UPPER(TRIM(NEW.sku));
    SET NEW.barcode = NULLIF(TRIM(NEW.barcode), '');
    IF NEW.sku IS NULL OR NEW.sku = '' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Укажите артикул товара';
    END IF;
END//

-- T2. Остаток вычисляется из журнала по товару, магазину и виду склада.
-- Блокировка карточки товара сериализует изменения даже при пустом журнале.
CREATE TRIGGER trg_stock_guard_bi BEFORE INSERT ON stock_operation
FOR EACH ROW
BEGIN
    DECLARE v_product INT DEFAULT NULL;
    DECLARE v_available DECIMAL(24,3);
    DECLARE v_last DATETIME;

    IF NEW.operation_type IS NULL OR NEW.operation_type NOT IN (0, 1, 2, 3)
       OR NEW.quantity IS NULL OR NEW.quantity <= 0
       OR NEW.operation_date IS NULL OR NEW.operation_date > NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверьте вид, количество и момент складского движения';
    END IF;
    IF (NEW.operation_type IN (0, 2)) <> (NEW.receipt_item_id IS NOT NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Продажа и возврат требуют ссылки на строку чека';
    END IF;

    IF NEW.receipt_item_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM receipt_item ri JOIN receipt r ON r.receipt_id = ri.receipt_id
        WHERE ri.receipt_item_id = NEW.receipt_item_id AND ri.product_id = NEW.product_id
          AND ri.warehouse_type_id = NEW.warehouse_type_id AND r.shop_id = NEW.shop_id
          AND ri.quantity = NEW.quantity AND r.created_at <= NEW.operation_date
          AND (NEW.operation_type = 0 OR EXISTS (
              SELECT 1 FROM sale_return sr WHERE sr.receipt_id = r.receipt_id
          ))
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Движение не соответствует строке чека или возврату';
    END IF;

    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_product = NULL;
        SELECT product_id INTO v_product FROM product WHERE product_id = NEW.product_id FOR UPDATE;
    END;
    IF v_product IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Номенклатура не найдена';
    END IF;

    -- Блокирующее чтение видит результат уже завершившегося списания другой кассы.
    SELECT COALESCE(SUM(CASE WHEN operation_type IN (1, 2) THEN quantity ELSE -quantity END), 0),
           MAX(operation_date)
    INTO v_available, v_last
    FROM stock_operation
    WHERE product_id = NEW.product_id AND shop_id = NEW.shop_id AND warehouse_type_id = NEW.warehouse_type_id
    LOCK IN SHARE MODE;

    IF NEW.operation_date < v_last THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Движение датировано раньше последней операции этого склада';
    END IF;
    IF NEW.operation_type IN (0, 3) AND NEW.quantity > v_available THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Расход превышает остаток на выбранном складе';
    END IF;
END//

-- T3. Синхронизация согласованной оплаты при изменении учётной суммы чека.
-- При исходном расхождении кассовую сумму меняет P3 после сверки строки и заголовка.
CREATE TRIGGER trg_receipt_cash_au AFTER UPDATE ON receipt
FOR EACH ROW
BEGIN
    IF NEW.receipt_id <> OLD.receipt_id OR NEW.shop_id <> OLD.shop_id
       OR NEW.employee_id <> OLD.employee_id OR NEW.created_at <> OLD.created_at
       OR NEW.cash_operation_id <> OLD.cash_operation_id OR NEW.bonus_rate <> OLD.bonus_rate THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Реквизиты проведённого чека менять нельзя';
    END IF;

    IF NOT (NEW.period_close_run_id <=> OLD.period_close_run_id) THEN
        IF OLD.period_close_run_id IS NOT NULL OR NOT EXISTS (
            SELECT 1 FROM period_close p
            WHERE p.run_id = NEW.period_close_run_id AND p.mode = 'POST'
              AND OLD.created_at BETWEEN p.period_start AND p.period_end
              AND (p.shop_id IS NULL OR p.shop_id = OLD.shop_id)
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек можно однократно привязать к проведению своего периода';
        END IF;
    END IF;

    IF NEW.total_amount <> OLD.total_amount THEN
        IF EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = OLD.receipt_id) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'По чеку проведён возврат, исправление запрещено';
        END IF;
        IF OLD.period_close_run_id IS NOT NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек зарегистрирован при закрытии периода';
        END IF;

        UPDATE cash_operation SET amount = NEW.total_amount
        WHERE cash_operation_id = NEW.cash_operation_id AND operation_type = 1 AND amount = OLD.total_amount;
        INSERT INTO audit_log (receipt_id, event_level, event_code, message_text)
        VALUES (NEW.receipt_id, 'INFO', IF(ROW_COUNT() = 1, 'CASH_SYNC', 'RECEIPT_AMOUNT_CHANGED'),
                CONCAT('Сумма чека изменена с ', OLD.total_amount, ' до ', NEW.total_amount, ' руб.'));
    END IF;
END//

-- Исторические движения исправляют отдельной записью, иначе портится прошлый остаток.
CREATE TRIGGER trg_stock_immutable_bu BEFORE UPDATE ON stock_operation
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Движение склада исправляют новой операцией';
END//

-- Товарный предел проверяется и при импорте строк.
CREATE TRIGGER trg_receipt_item_discount_bi BEFORE INSERT ON receipt_item
FOR EACH ROW
BEGIN
    DECLARE v_period_close_run_id CHAR(36) DEFAULT NULL;
    DECLARE v_limit DECIMAL(5,2) DEFAULT NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_period_close_run_id = NULL;
        SELECT period_close_run_id INTO v_period_close_run_id
        FROM receipt WHERE receipt_id = NEW.receipt_id LOCK IN SHARE MODE;
    END;
    IF v_period_close_run_id IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'В закрытый чек нельзя добавить позицию';
    END IF;

    BEGIN
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_limit = NULL;
        SELECT max_discount_percent INTO v_limit FROM product WHERE product_id = NEW.product_id LOCK IN SHARE MODE;
    END;
    IF NEW.discount_percent > v_limit THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Скидка превышает лимит товара';
    END IF;
END//

-- P3 вправе исправить учётный итог строки. Состав и снимок цены остаются историческими фактами.
CREATE TRIGGER trg_receipt_item_guard_bu BEFORE UPDATE ON receipt_item
FOR EACH ROW
BEGIN
    IF NEW.receipt_item_id <> OLD.receipt_item_id OR NEW.receipt_id <> OLD.receipt_id
       OR NEW.product_id <> OLD.product_id OR NEW.warehouse_type_id <> OLD.warehouse_type_id
       OR NEW.quantity <> OLD.quantity OR NEW.catalog_unit_price <> OLD.catalog_unit_price
       OR NEW.discount_percent <> OLD.discount_percent THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Реквизиты строки проведённого чека менять нельзя';
    END IF;
    IF NEW.total_amount <> OLD.total_amount AND (
        EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = OLD.receipt_id)
        OR EXISTS (SELECT 1 FROM receipt WHERE receipt_id = OLD.receipt_id AND period_close_run_id IS NOT NULL)
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Строка возвращённого или закрытого чека защищена';
    END IF;
END//

-- У чека может быть только оплата. Тип и основание кассовой записи фиксируются при создании.
CREATE TRIGGER trg_receipt_payment_bi BEFORE INSERT ON receipt
FOR EACH ROW
BEGIN
    IF NEW.period_close_run_id IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Новый чек нельзя зарегистрировать как закрытый';
    END IF;
    IF EXISTS (SELECT 1 FROM cash_operation c
        WHERE c.cash_operation_id = NEW.cash_operation_id AND c.operation_type <> 1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Чек должен ссылаться на оплату, а не на выплату';
    END IF;
END//

CREATE TRIGGER trg_cash_source_bu BEFORE UPDATE ON cash_operation
FOR EACH ROW
BEGIN
    IF NEW.cash_operation_id <> OLD.cash_operation_id OR NEW.operation_type <> OLD.operation_type
       OR NOT (NEW.refund_receipt_id <=> OLD.refund_receipt_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Основание и вид кассовой операции менять нельзя';
    END IF;
END//

CREATE TRIGGER trg_bonus_guard_bi BEFORE INSERT ON bonus_operation
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM receipt r WHERE r.receipt_id = NEW.receipt_id
          AND r.bonus_rate > 0 AND r.created_at <= NEW.operation_date
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Бонусная операция требует чек со ставкой по карте';
    END IF;
    IF NEW.operation_type = 1 AND NOT EXISTS (
        SELECT 1 FROM client WHERE client_id = NEW.client_id AND bonus_card_number IS NOT NULL
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Для начисления бонусов нужна карта покупателя';
    END IF;
    IF NEW.operation_type IN (0, 3) AND NOT EXISTS (
        SELECT 1 FROM bonus_operation
        WHERE receipt_id = NEW.receipt_id AND client_id = NEW.client_id AND operation_type = 1
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Поправка бонусов требует исходного начисления на ту же карту';
    END IF;
    IF (NEW.operation_type = 0) <> EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = NEW.receipt_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Сторно требуется только по оформленному возврату';
    END IF;
END//

DELIMITER ;

-- Примеры Q1–Q3 для демонстрации после загрузки данных.
-- Q1
-- SELECT * FROM `client_card_contacts` WHERE `bonus_card_number` = '0099000001' ORDER BY `client_name`, `email`;
-- Q2
-- SELECT * FROM `shop_sales_summary` WHERE `receipt_count` >= 5 ORDER BY `shop_revenue` DESC, `shop_id`;
-- Q3
-- SELECT * FROM `product_sales_summary` ORDER BY `total_revenue` DESC, `sku`;

-- 05_data.sql

-- Учебное наполнение MySQL. Персональные данные и банковские реквизиты вымышлены.
-- Запуск после 04_schema.sql и 06_logic.sql, одним подключением без --force.

SET NAMES utf8mb4;
USE wine_retail;
START TRANSACTION;

-- География, должности, товары, цены и склады.
INSERT INTO `country` (`country_id`, `name`) VALUES
	(1, 'Россия'),
	(2, 'Беларусь'),
	(3, 'Армения'),
	(4, 'Грузия'),
	(5, 'Франция'),
	(6, 'Италия'),
	(7, 'Испания'),
	(8, 'Германия'),
	(9, 'Португалия'),
	(10, 'Чили');

INSERT INTO `job_position` (`job_position_id`, `name`, `salary`) VALUES
	(1, 'Продавец-кассир', 65000.00),
	(2, 'Старший продавец', 72000.00),
	(3, 'Администратор магазина', 85000.00),
	(4, 'Директор магазина', 110000.00),
	(5, 'Товаровед', 75000.00),
	(6, 'Кладовщик', 60000.00),
	(7, 'Грузчик', 55000.00),
	(8, 'Мерчандайзер', 62000.00),
	(9, 'Бухгалтер', 90000.00),
	(10, 'Менеджер по закупкам', 95000.00);

INSERT INTO `product` (`product_id`, `name`, `description`, `sku`, `barcode`) VALUES
	(1, 'Вино «Южная лоза» красное сухое, 0,75 л', 'Красное сухое вино; крепость 13%.', 'ALC-0001', '2900000000018'),
	(2, 'Вино «Белый берег» белое сухое, 0,75 л', 'Белое сухое вино; крепость 12%.', 'ALC-0002', '2900000000025'),
	(3, 'Вино «Розовый сад» розовое полусухое, 0,75 л', 'Розовое полусухое вино; крепость 11,5%.', 'ALC-0003', '2900000000032'),
	(4, 'Игристое «Золотой вечер» брют, 0,75 л', 'Белое игристое вино брют; крепость 12%.', 'ALC-0004', '2900000000049'),
	(5, 'Водка «Северный стандарт», 0,5 л', 'Водка; крепость 40%.', 'ALC-0005', '2900000000056'),
	(6, 'Коньяк «Дубовая бочка» 5 лет, 0,5 л', 'Коньяк пятилетний; крепость 40%.', 'ALC-0006', '2900000000063'),
	(7, 'Виски «Старый мельник», 0,7 л', 'Купажированный виски; крепость 40%.', 'ALC-0007', '2900000000070'),
	(8, 'Ром «Карибский ветер» светлый, 0,7 л', 'Светлый ром; крепость 40%.', 'ALC-0008', '2900000000087'),
	(9, 'Джин «Можжевеловый лес», 0,7 л', 'Сухой джин; крепость 40%.', 'ALC-0009', '2900000000094'),
	(10, 'Пиво «Янтарное» светлое, 0,5 л', 'Светлое фильтрованное пиво; крепость 4,5%.', 'ALC-0010', '2900000000100');

INSERT INTO `warehouse_type` (`warehouse_type_id`, `name`) VALUES
	(1, 'Основной склад'),
	(2, 'Склад торгового зала'),
	(3, 'Резервный склад'),
	(4, 'Распределительный склад'),
	(5, 'Транзитный склад'),
	(6, 'Склад интернет-заказов'),
	(7, 'Склад оптовых заказов'),
	(8, 'Склад сезонного запаса'),
	(9, 'Склад ответственного хранения'),
	(10, 'Склад временного хранения');

INSERT INTO `region` (`region_id`, `country_id`, `name`) VALUES
	(1, 1, 'Москва'),
	(2, 1, 'Московская область'),
	(3, 1, 'Санкт-Петербург'),
	(4, 1, 'Ленинградская область'),
	(5, 1, 'Республика Татарстан'),
	(6, 1, 'Нижегородская область'),
	(7, 1, 'Свердловская область'),
	(8, 1, 'Новосибирская область'),
	(9, 1, 'Ростовская область'),
	(10, 1, 'Краснодарский край');

INSERT INTO `product_price` (`product_price_id`, `product_id`, `price_date`, `price`) VALUES
	(1, 1, '2026-09-01 00:00:00', 799.00),
	(2, 2, '2026-09-01 00:00:00', 749.00),
	(3, 3, '2026-09-01 00:00:00', 699.00),
	(4, 4, '2026-09-01 00:00:00', 999.00),
	(5, 5, '2026-09-01 00:00:00', 549.00),
	(6, 6, '2026-09-01 00:00:00', 1299.00),
	(7, 7, '2026-09-01 00:00:00', 1899.00),
	(8, 8, '2026-09-01 00:00:00', 1599.00),
	(9, 9, '2026-09-01 00:00:00', 1499.00),
	(10, 10, '2026-09-01 00:00:00', 129.00);

INSERT INTO `settlement` (`settlement_id`, `region_id`, `name`) VALUES
	(1, 1, 'Москва'),
	(2, 2, 'Химки'),
	(3, 3, 'Санкт-Петербург'),
	(4, 4, 'Гатчина'),
	(5, 5, 'Казань'),
	(6, 6, 'Нижний Новгород'),
	(7, 7, 'Екатеринбург'),
	(8, 8, 'Новосибирск'),
	(9, 9, 'Ростов-на-Дону'),
	(10, 10, 'Краснодар');

INSERT INTO `street` (`street_id`, `settlement_id`, `name`) VALUES
    (1, 1, 'Учебная улица 01'),
    (2, 2, 'Учебная улица 02'),
    (3, 3, 'Учебная улица 03'),
    (4, 4, 'Учебная улица 04'),
    (5, 5, 'Учебная улица 05'),
    (6, 6, 'Учебная улица 06'),
    (7, 7, 'Учебная улица 07'),
    (8, 8, 'Учебная улица 08'),
    (9, 9, 'Учебная улица 09'),
    (10, 10, 'Учебная улица 10');

INSERT INTO `house` (`house_id`, `street_id`, `number`) VALUES
    (1, 1, 'Т-101'),
    (2, 2, 'Т-102'),
    (3, 3, 'Т-103'),
    (4, 4, 'Т-104'),
    (5, 5, 'Т-105'),
    (6, 6, 'Т-106'),
    (7, 7, 'Т-107'),
    (8, 8, 'Т-108'),
    (9, 9, 'Т-109'),
    (10, 10, 'Т-110');

INSERT INTO `apartment` (`apartment_id`, `house_id`, `number`) VALUES
    (1, 1, 'Т-ПОМ-01'),
    (2, 2, 'Т-ПОМ-02'),
    (3, 3, 'Т-ПОМ-03'),
    (4, 4, 'Т-ПОМ-04'),
    (5, 5, 'Т-ПОМ-05'),
    (6, 6, 'Т-ПОМ-06'),
    (7, 7, 'Т-ПОМ-07'),
    (8, 8, 'Т-ПОМ-08'),
    (9, 9, 'Т-ПОМ-09'),
    (10, 10, 'Т-ПОМ-10'),
    (11, 1, 'Т-ПОМ-11'),
    (12, 2, 'Т-ПОМ-12'),
    (13, 3, 'Т-ПОМ-13'),
    (14, 4, 'Т-ПОМ-14'),
    (15, 5, 'Т-ПОМ-15'),
    (16, 6, 'Т-ПОМ-16'),
    (17, 7, 'Т-ПОМ-17'),
    (18, 8, 'Т-ПОМ-18'),
    (19, 9, 'Т-ПОМ-19'),
    (20, 10, 'Т-ПОМ-20');

INSERT INTO product(product_id,name,description,sku,barcode) VALUES
    (101,'Штопор складной','Сопутствующий товар: ручной штопор.','ACC-0001','2900000010192'),
    (102,'Пробка вакуумная','Сопутствующий товар: многоразовая пробка.','ACC-0002','2900000010208');

INSERT INTO product_price(product_price_id,product_id,price_date,price) VALUES
    (101,101,'2026-09-01',390.00),(102,102,'2026-09-01',250.00);

UPDATE product SET max_discount_percent = 10 WHERE product_id IN (101,102);

-- Сотрудники, покупатели, поставщики и магазины.
INSERT INTO `client` (`client_id`, `surname`, `first_name`, `patronymic`, `birth_date`, `gender`, `bonus_card_number`) VALUES
    (1, 'Учебный-Клиент-01', 'Алексей', NULL, '1978-04-14', 1, '0099000001'),
    (2, 'Учебный-Клиент-02', 'Алина', NULL, '1979-07-15', 2, '0099000002'),
    (3, 'Учебный-Клиент-03', 'Алексей', NULL, '1980-10-16', 1, '0099000003'),
    (4, 'Учебный-Клиент-04', 'Алина', NULL, '1981-01-17', 2, '0099000004'),
    (5, 'Учебный-Клиент-05', 'Алексей', NULL, '1982-04-18', 1, '0099000005'),
    (6, 'Учебный-Клиент-06', 'Алина', NULL, '1983-07-19', 2, '0099000006'),
    (7, 'Учебный-Клиент-07', 'Алексей', NULL, '1984-10-20', 1, '0099000007'),
    (8, 'Учебный-Клиент-08', 'Алина', NULL, '1985-01-21', 2, '0099000008'),
    (9, 'Учебный-Клиент-09', 'Алексей', NULL, '1986-04-22', 1, '0099000009'),
    (10, 'Учебный-Клиент-10', 'Алина', NULL, '1987-07-23', 2, '0099000010'),
    (11, 'Учебный-Клиент-11', 'Алексей', NULL, '2011-10-24', 1, NULL);

INSERT INTO `supplier` (`supplier_id`, `legal_name`, `tax_id`, `registration_number`, `tax_registration_code`, `contact_person`) VALUES
    (1, 'ООО «Учебный поставщик 01»', '0000000019', '0000000000012', '000000100', 'Учебный представитель 01'),
    (2, 'ООО «Учебный поставщик 02»', '0000000026', '0000000000023', '000000200', 'Учебный представитель 02'),
    (3, 'ООО «Учебный поставщик 03»', '0000000033', '0000000000034', '000000300', 'Учебный представитель 03'),
    (4, 'ООО «Учебный поставщик 04»', '0000000041', '0000000000045', '000000400', 'Учебный представитель 04'),
    (5, 'ООО «Учебный поставщик 05»', '0000000058', '0000000000056', '000000500', 'Учебный представитель 05'),
    (6, 'ООО «Учебный поставщик 06»', '0000000065', '0000000000067', '000000600', 'Учебный представитель 06'),
    (7, 'ООО «Учебный поставщик 07»', '0000000072', '0000000000078', '000000700', 'Учебный представитель 07'),
    (8, 'ООО «Учебный поставщик 08»', '0000000080', '0000000000089', '000000800', 'Учебный представитель 08'),
    (9, 'ООО «Учебный поставщик 09»', '0000000097', '0000000000090', '000000900', 'Учебный представитель 09'),
    (10, 'ООО «Учебный поставщик 10»', '0000000107', '0000000000101', '000001000', 'Учебный представитель 10');

INSERT INTO bank (bank_id, name, tax_id, registration_number, domestic_bank_code, correspondent_account) VALUES
    (1, 'Тестовый банк 01', '0000000516', '0000000000518', '000000190', '00000000000000000102'),
    (2, 'Тестовый банк 02', '0000000523', '0000000000529', '000000290', '00000000000000000202'),
    (3, 'Тестовый банк 03', '0000000531', '0000000000530', '000000390', '00000000000000000302'),
    (4, 'Тестовый банк 04', '0000000548', '0000000000541', '000000490', '00000000000000000402'),
    (5, 'Тестовый банк 05', '0000000555', '0000000000551', '000000590', '00000000000000000502'),
    (6, 'Тестовый банк 06', '0000000562', '0000000000562', '000000690', '00000000000000000602'),
    (7, 'Тестовый банк 07', '0000000570', '0000000000573', '000000790', '00000000000000000702'),
    (8, 'Тестовый банк 08', '0000000587', '0000000000584', '000000890', '00000000000000000802'),
    (9, 'Тестовый банк 09', '0000000594', '0000000000595', '000000990', '00000000000000000902'),
    (10, 'Тестовый банк 10', '0000000604', '0000000000606', '000001090', '00000000000000001002');

INSERT INTO supplier_bank_account (supplier_bank_account_id, supplier_id, bank_id, settlement_account) VALUES
    (1, 1, 1, '00000000000000000101'),
    (2, 2, 2, '00000000000000000201'),
    (3, 3, 3, '00000000000000000301'),
    (4, 4, 4, '00000000000000000401'),
    (5, 5, 5, '00000000000000000501'),
    (6, 6, 6, '00000000000000000601'),
    (7, 7, 7, '00000000000000000701'),
    (8, 8, 8, '00000000000000000801'),
    (9, 9, 9, '00000000000000000901'),
    (10, 10, 10, '00000000000000001001');

INSERT INTO `supplier_product` (`supplier_id`, `product_id`) VALUES
	(1, 1),
	(2, 2),
	(3, 3),
	(4, 4),
	(5, 5),
	(6, 6),
	(7, 7),
	(8, 8),
	(9, 9),
	(10, 10);

INSERT INTO `employee` (`employee_id`, `surname`, `first_name`, `patronymic`, `birth_date`, `gender`, `employment_date`, `dismissal_date`, `social_insurance_number`, `tax_id`, `medical_book_number`, `job_position_id`, `registration_apartment_id`, `residential_apartment_id`) VALUES
    (1, 'Учебный-Сотрудник-01', 'Алексей', NULL, '1978-04-14', 1, '2024-01-01', NULL, '00090000156', '000000000185', 'ТЕСТ-МК-001', 1, 11, 11),
    (2, 'Учебный-Сотрудник-02', 'Алина', NULL, '1979-07-15', 2, '2024-02-01', NULL, '00090000257', '000000000259', 'ТЕСТ-МК-002', 1, 12, 12),
    (3, 'Учебный-Сотрудник-03', 'Алексей', NULL, '1980-10-16', 1, '2024-03-01', NULL, '00090000358', '000000000322', 'ТЕСТ-МК-003', 1, 13, 13),
    (4, 'Учебный-Сотрудник-04', 'Алина', NULL, '1981-01-17', 2, '2024-04-01', NULL, '00090000459', '000000000403', 'ТЕСТ-МК-004', 1, 14, 14),
    (5, 'Учебный-Сотрудник-05', 'Алексей', NULL, '1982-04-18', 1, '2024-05-01', NULL, '00090000560', '000000000570', 'ТЕСТ-МК-005', 1, 15, 15),
    (6, 'Учебный-Сотрудник-06', 'Алина', NULL, '1983-07-19', 2, '2024-06-01', NULL, '00090000661', '000000000643', 'ТЕСТ-МК-006', 1, 16, 16),
    (7, 'Учебный-Сотрудник-07', 'Алексей', NULL, '1984-10-20', 1, '2024-07-01', NULL, '00090000762', '000000000717', 'ТЕСТ-МК-007', 1, 17, 17),
    (8, 'Учебный-Сотрудник-08', 'Алина', NULL, '1985-01-21', 2, '2024-08-01', NULL, '00090000863', '000000000891', 'ТЕСТ-МК-008', 1, 18, 18),
    (9, 'Учебный-Сотрудник-09', 'Алексей', NULL, '1986-04-22', 1, '2024-09-01', NULL, '00090000964', '000000000964', 'ТЕСТ-МК-009', 1, 19, 19),
    (10, 'Учебный-Сотрудник-10', 'Алина', NULL, '1987-07-23', 2, '2024-10-01', NULL, '00090001057', '000000001069', 'ТЕСТ-МК-010', 1, 20, 20);

INSERT INTO `shop` (`shop_id`, `name`, `apartment_id`) VALUES
	(1, 'Винлаб — Москва', 1),
	(2, 'Винлаб — Химки', 2),
	(3, 'Винлаб — Санкт-Петербург', 3),
	(4, 'Винлаб — Гатчина', 4),
	(5, 'Винлаб — Казань', 5),
	(6, 'Винлаб — Нижний Новгород', 6),
	(7, 'Винлаб — Екатеринбург', 7),
	(8, 'Винлаб — Новосибирск', 8),
	(9, 'Винлаб — Ростов-на-Дону', 9),
	(10, 'Винлаб — Краснодар', 10);

INSERT INTO `contact` (`contact_id`, `client_id`, `employee_id`, `phone_number`, `email`) VALUES
    (1, 1, NULL, '+0-000-000-00-01', 'customer-01@wine-retail.invalid'),
    (2, 2, NULL, '+0-000-000-00-02', 'customer-02@wine-retail.invalid'),
    (3, 3, NULL, '+0-000-000-00-03', 'customer-03@wine-retail.invalid'),
    (4, 4, NULL, '+0-000-000-00-04', 'customer-04@wine-retail.invalid'),
    (5, 5, NULL, '+0-000-000-00-05', 'customer-05@wine-retail.invalid'),
    (6, 6, NULL, '+0-000-000-00-06', 'customer-06@wine-retail.invalid'),
    (7, 7, NULL, '+0-000-000-00-07', 'customer-07@wine-retail.invalid'),
    (8, 8, NULL, '+0-000-000-00-08', 'customer-08@wine-retail.invalid'),
    (9, 9, NULL, '+0-000-000-00-09', 'customer-09@wine-retail.invalid'),
    (10, 10, NULL, '+0-000-000-00-10', 'customer-10@wine-retail.invalid'),
    (11, NULL, 1, '+0-000-000-00-11', 'staff-11@wine-retail.invalid'),
    (12, NULL, 2, '+0-000-000-00-12', 'staff-12@wine-retail.invalid'),
    (13, NULL, 3, '+0-000-000-00-13', 'staff-13@wine-retail.invalid'),
    (14, NULL, 4, '+0-000-000-00-14', 'staff-14@wine-retail.invalid'),
    (15, NULL, 5, '+0-000-000-00-15', 'staff-15@wine-retail.invalid'),
    (16, NULL, 6, '+0-000-000-00-16', 'staff-16@wine-retail.invalid'),
    (17, NULL, 7, '+0-000-000-00-17', 'staff-17@wine-retail.invalid'),
    (18, NULL, 8, '+0-000-000-00-18', 'staff-18@wine-retail.invalid'),
    (19, NULL, 9, '+0-000-000-00-19', 'staff-19@wine-retail.invalid'),
    (20, NULL, 10, '+0-000-000-00-20', 'staff-20@wine-retail.invalid');

INSERT INTO supplier_product(supplier_id,product_id) VALUES (1,101),(2,102),(3,101),(3,102);


-- Для каждой из 12 позиций сохранена исходная цена с 1 сентября и добавлены
-- четыре более ранние цены. Это позволяет проверять выбор цены на дату.
INSERT INTO product_price (product_id, price_date, price)
SELECT pp.product_id, DATE_ADD('2026-05-01 00:00:00', INTERVAL h.months MONTH),
       ROUND(pp.price * (0.88 + h.months * 0.03), 2)
FROM product_price pp
CROSS JOIN (SELECT 0 AS months UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3) h
WHERE pp.price_date = '2026-09-01 00:00:00'
ORDER BY pp.product_id, h.months;

CREATE TEMPORARY TABLE seed_sale (
    receipt_id INT NOT NULL PRIMARY KEY,
    employee_id INT NOT NULL,
    shop_id INT NOT NULL,
    client_id INT,
    sold_at DATETIME NOT NULL,
    bonus_rate DECIMAL(5,2) NOT NULL,
    product_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    unit_price DECIMAL(12,2) NOT NULL,
    discount_percent DECIMAL(5,2) NOT NULL,
    sale_stock_id INT NOT NULL,
    returned_at DATETIME
) ENGINE=InnoDB;

-- Исходные 52 продажи. Дата связанного складского расхода берётся из часа и даты чека.
INSERT INTO seed_sale (receipt_id, employee_id, shop_id, client_id, sold_at, bonus_rate,
                      product_id, warehouse_type_id, quantity, unit_price, discount_percent, sale_stock_id, returned_at) VALUES
    (1, 1, 1, 1, '2026-10-02 15:01:00', 5.00, 1, 1, 1.000, 799.00, 0, 11, NULL),
    (2, 2, 2, 2, '2026-10-03 15:02:00', 5.00, 2, 2, 2.000, 749.00, 0, 12, NULL),
    (3, 3, 3, 3, '2026-10-04 15:03:00', 5.00, 3, 3, 3.000, 699.00, 0, 13, NULL),
    (4, 4, 4, 4, '2026-10-05 15:04:00', 5.00, 4, 4, 1.000, 999.00, 0, 14, NULL),
    (5, 5, 5, 5, '2026-10-06 15:05:00', 5.00, 5, 5, 2.000, 549.00, 0, 15, NULL),
    (6, 6, 6, 6, '2026-10-07 15:06:00', 5.00, 6, 6, 1.000, 1299.00, 0, 16, NULL),
    (7, 7, 7, 7, '2026-10-08 15:07:00', 5.00, 7, 7, 1.000, 1899.00, 0, 17, NULL),
    (8, 8, 8, 8, '2026-10-09 15:08:00', 5.00, 8, 8, 2.000, 1599.00, 0, 18, NULL),
    (9, 9, 9, 9, '2026-10-10 15:09:00', 5.00, 9, 9, 1.000, 1499.00, 0, 19, NULL),
    (10, 10, 10, 10, '2026-10-11 15:10:00', 5.00, 10, 10, 6.000, 129.00, 0, 20, NULL),
    (11, 1, 1, 1, '2026-11-16 09:46:38', 3.00, 1, 1, 1.000, 799.00, 0, 21, NULL),
    (12, 1, 1, 1, '2026-11-16 09:46:40', 3.00, 1, 1, 1.000, 799.00, 0, 22, NULL),
    (101, 1, 1, 1, '2026-11-01 12:15:00', 3.00, 1, 1, 1.000, 799.00, 0, 101, NULL),
    (102, 2, 2, 2, '2026-11-01 13:50:00', 3.00, 2, 2, 2.000, 749.00, 0, 102, NULL),
    (103, 3, 3, 3, '2026-11-01 15:25:00', 3.00, 3, 3, 3.000, 699.00, 0, 103, NULL),
    (104, 4, 4, 4, '2026-11-01 17:00:00', 3.00, 4, 4, 1.000, 999.00, 0, 104, NULL),
    (105, 5, 5, 5, '2026-11-02 12:15:00', 3.00, 5, 5, 2.000, 549.00, 0, 105, NULL),
    (106, 6, 6, 6, '2026-11-02 13:50:00', 3.00, 6, 6, 3.000, 1299.00, 0, 106, NULL),
    (107, 7, 7, 7, '2026-11-02 15:25:00', 3.00, 7, 7, 1.000, 1899.00, 0, 107, NULL),
    (108, 8, 8, 8, '2026-11-02 17:00:00', 3.00, 8, 8, 2.000, 1599.00, 0, 108, NULL),
    (109, 9, 9, 9, '2026-11-03 12:15:00', 3.00, 9, 9, 3.000, 1499.00, 0, 109, NULL),
    (110, 10, 10, 10, '2026-11-03 13:50:00', 3.00, 10, 10, 1.000, 129.00, 0, 110, NULL),
    (111, 1, 1, 1, '2026-11-03 15:25:00', 3.00, 1, 1, 3.000, 799.00, 0, 111, NULL),
    (112, 2, 2, 2, '2026-11-03 17:00:00', 3.00, 2, 2, 1.000, 749.00, 0, 112, NULL),
    (113, 3, 3, 3, '2026-11-04 12:15:00', 3.00, 3, 3, 2.000, 699.00, 0, 113, NULL),
    (114, 4, 4, 4, '2026-11-04 13:50:00', 3.00, 4, 4, 3.000, 999.00, 0, 114, NULL),
    (115, 5, 5, 5, '2026-11-04 15:25:00', 3.00, 5, 5, 1.000, 549.00, 0, 115, NULL),
    (116, 6, 6, 6, '2026-11-04 17:00:00', 3.00, 6, 6, 2.000, 1299.00, 0, 116, NULL),
    (117, 7, 7, 7, '2026-11-05 12:15:00', 3.00, 7, 7, 3.000, 1899.00, 0, 117, NULL),
    (118, 8, 8, 8, '2026-11-05 13:50:00', 3.00, 8, 8, 1.000, 1599.00, 0, 118, NULL),
    (119, 9, 9, 9, '2026-11-05 15:25:00', 3.00, 9, 9, 2.000, 1499.00, 0, 119, NULL),
    (120, 10, 10, 10, '2026-11-05 17:00:00', 3.00, 10, 10, 3.000, 129.00, 0, 120, NULL),
    (121, 1, 1, 1, '2026-11-06 12:15:00', 3.00, 1, 1, 2.000, 799.00, 0, 121, NULL),
    (122, 2, 2, 2, '2026-11-06 13:50:00', 3.00, 2, 2, 3.000, 749.00, 0, 122, NULL),
    (123, 3, 3, 3, '2026-11-06 15:25:00', 3.00, 3, 3, 1.000, 699.00, 0, 123, NULL),
    (124, 4, 4, 4, '2026-11-06 17:00:00', 3.00, 4, 4, 2.000, 999.00, 0, 124, NULL),
    (125, 5, 5, 5, '2026-11-07 12:15:00', 3.00, 5, 5, 3.000, 549.00, 0, 125, NULL),
    (126, 6, 6, 6, '2026-11-07 13:50:00', 3.00, 6, 6, 1.000, 1299.00, 0, 126, NULL),
    (127, 7, 7, 7, '2026-11-07 15:25:00', 3.00, 7, 7, 2.000, 1899.00, 0, 127, NULL),
    (128, 8, 8, 8, '2026-11-07 17:00:00', 3.00, 8, 8, 3.000, 1599.00, 0, 128, NULL),
    (129, 9, 9, 9, '2026-11-08 12:15:00', 3.00, 9, 9, 1.000, 1499.00, 0, 129, NULL),
    (130, 10, 10, 10, '2026-11-08 13:50:00', 3.00, 10, 10, 2.000, 129.00, 0, 130, NULL),
    (131, 1, 1, 1, '2026-11-08 15:25:00', 3.00, 1, 1, 1.000, 799.00, 0, 131, NULL),
    (132, 2, 2, 2, '2026-11-08 17:00:00', 3.00, 2, 2, 2.000, 749.00, 0, 132, NULL),
    (133, 3, 3, 3, '2026-11-09 12:15:00', 3.00, 3, 3, 3.000, 699.00, 0, 133, NULL),
    (134, 4, 4, 4, '2026-11-09 13:50:00', 3.00, 4, 4, 1.000, 999.00, 0, 134, NULL),
    (135, 5, 5, 5, '2026-11-09 15:25:00', 3.00, 5, 5, 2.000, 549.00, 0, 135, NULL),
    (136, 6, 6, 6, '2026-11-09 17:00:00', 3.00, 6, 6, 3.000, 1299.00, 0, 136, NULL),
    (137, 7, 7, 7, '2026-11-10 12:15:00', 3.00, 7, 7, 1.000, 1899.00, 0, 137, NULL),
    (138, 8, 8, 8, '2026-11-10 13:50:00', 3.00, 8, 8, 2.000, 1599.00, 0, 138, NULL),
    (139, 9, 9, 9, '2026-11-10 15:25:00', 3.00, 9, 9, 3.000, 1499.00, 0, 139, NULL),
    (140, 10, 10, 10, '2026-11-10 17:00:00', 3.00, 10, 10, 1.000, 129.00, 0, 140, NULL);

-- 360 дополнительных продаж аксессуаров в десяти магазинах. У 50 покупок
-- оформлен полный возврат через 1–3 дня. Остатки учебного склада № 1 сохранены.
INSERT INTO seed_sale
WITH RECURSIVE seq AS (
    SELECT 0 AS n UNION ALL SELECT n + 1 FROM seq WHERE n < 359
), sample AS (
    SELECT n, 1 + MOD(n, 10) AS location_id, 101 + MOD(n DIV 10 + MOD(n, 10), 2) AS sku_id,
           TIMESTAMPADD(MINUTE, 35 * MOD(n, 13), TIMESTAMPADD(DAY, n DIV 10, '2026-09-01 10:00:00')) AS sold_at
    FROM seq
)
SELECT 1000 + n, location_id, location_id, IF(MOD(n, 5) = 0, NULL, 1 + MOD(n DIV 3, 10)),
       sold_at, IF(MOD(n, 5) = 0, 0, 3), sku_id, 2, 1 + (MOD(n, 6) = 0),
       IF(sku_id = 101, 390, 250), CASE WHEN MOD(n, 8) = 0 THEN 10 WHEN MOD(n, 5) = 1 THEN 5 ELSE 0 END,
       1000 + n, IF(n <= 343 AND MOD(n, 7) = 0, TIMESTAMPADD(DAY, 1 + MOD(n, 3), sold_at), NULL)
FROM sample;

CREATE TEMPORARY TABLE seed_sale_line (
    receipt_item_id INT NOT NULL PRIMARY KEY,
    receipt_id INT NOT NULL,
    product_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    unit_price DECIMAL(12,2) NOT NULL,
    discount_percent DECIMAL(5,2) NOT NULL,
    amount DECIMAL(12,2) NOT NULL,
    stock_id INT NOT NULL,
    KEY ix_seed_line_receipt (receipt_id)
) ENGINE=InnoDB;

INSERT INTO seed_sale_line
SELECT receipt_id, receipt_id, product_id, warehouse_type_id, quantity, unit_price,
       discount_percent, ROUND(quantity * unit_price * (100 - discount_percent) / 100, 2), sale_stock_id
FROM seed_sale;

-- В каждом двенадцатом дополнительном чеке есть второй артикул.
INSERT INTO seed_sale_line
SELECT receipt_id + 1000, receipt_id, 203 - product_id, warehouse_type_id,
       1, IF(product_id = 101, 250, 390), 0, IF(product_id = 101, 250, 390), receipt_id + 1000
FROM seed_sale WHERE receipt_id >= 1000 AND MOD(receipt_id - 1000, 12) = 0;

INSERT INTO cash_operation (cash_operation_id, operation_type, amount, basis, operation_date)
SELECT s.receipt_id, 1, SUM(l.amount), CONCAT('Оплата чека №', s.receipt_id), s.sold_at
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id
GROUP BY s.receipt_id, s.sold_at ORDER BY s.receipt_id;

INSERT INTO receipt (receipt_id, employee_id, cash_operation_id, shop_id, created_at, total_amount, bonus_rate)
SELECT s.receipt_id, s.employee_id, s.receipt_id, s.shop_id, s.sold_at, c.amount, s.bonus_rate
FROM seed_sale s JOIN cash_operation c ON c.cash_operation_id = s.receipt_id;

INSERT INTO receipt_item
    (receipt_item_id, receipt_id, product_id, warehouse_type_id, quantity, catalog_unit_price, discount_percent, total_amount)
SELECT receipt_item_id, receipt_id, product_id, warehouse_type_id, quantity, unit_price, discount_percent, amount
FROM seed_sale_line ORDER BY receipt_item_id;

INSERT INTO bonus_operation (bonus_operation_id, client_id, receipt_id, operation_type, amount, operation_date)
SELECT r.receipt_id, s.client_id, r.receipt_id, 1, ROUND(r.total_amount * r.bonus_rate / 100, 2), r.created_at
FROM receipt r JOIN seed_sale s ON s.receipt_id = r.receipt_id WHERE r.bonus_rate > 0 ORDER BY r.receipt_id;

INSERT INTO sale_return (receipt_id, employee_id, reason)
SELECT receipt_id, employee_id,
       CASE MOD(receipt_id, 3) WHEN 0 THEN 'Штопор или пробка не подошли'
           WHEN 1 THEN 'Не подошёл комплект' ELSE 'Возврат неиспользованного аксессуара' END
FROM seed_sale WHERE returned_at IS NOT NULL;

INSERT INTO cash_operation (cash_operation_id, refund_receipt_id, operation_type, amount, basis, operation_date)
SELECT 3000 + s.receipt_id, s.receipt_id, 0, r.total_amount, CONCAT('Возврат по чеку №', s.receipt_id), s.returned_at
FROM seed_sale s JOIN receipt r ON r.receipt_id = s.receipt_id WHERE s.returned_at IS NOT NULL;

INSERT INTO bonus_operation (bonus_operation_id, client_id, receipt_id, operation_type, amount, operation_date)
SELECT 3000 + s.receipt_id, b.client_id, s.receipt_id, 0, b.amount, s.returned_at
FROM seed_sale s JOIN bonus_operation b ON b.receipt_id = s.receipt_id AND b.operation_type = 1
WHERE s.returned_at IS NOT NULL;

CREATE TEMPORARY TABLE seed_movement (
    stock_operation_id INT NOT NULL PRIMARY KEY,
    product_id INT NOT NULL,
    shop_id INT NOT NULL,
    warehouse_type_id INT NOT NULL,
    receipt_item_id INT,
    operation_type TINYINT NOT NULL,
    quantity DECIMAL(12,3) NOT NULL,
    operation_date DATETIME NOT NULL
) ENGINE=InnoDB;

-- 50 исходных поступлений. Месяц неполных приходных дат принят за октябрь 2026.
INSERT INTO seed_movement (stock_operation_id, product_id, shop_id, warehouse_type_id,
                          receipt_item_id, operation_type, quantity, operation_date) VALUES
    (1, 1, 1, 1, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (2, 2, 2, 2, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (3, 3, 3, 3, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (4, 4, 4, 4, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (5, 5, 5, 5, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (6, 6, 6, 6, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (7, 7, 7, 7, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (8, 8, 8, 8, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (9, 9, 9, 9, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (10, 10, 10, 10, NULL, 1, 100.000, '2026-10-01 09:00:00'),
    (601, 101, 1, 1, NULL, 1, 6.000, '2026-10-04 09:00:00'),
    (602, 101, 2, 1, NULL, 1, 8.000, '2026-10-04 09:00:00'),
    (603, 101, 3, 1, NULL, 1, 10.000, '2026-10-04 09:00:00'),
    (604, 101, 4, 1, NULL, 1, 12.000, '2026-10-04 09:00:00'),
    (605, 101, 5, 1, NULL, 1, 5.000, '2026-10-04 09:00:00'),
    (606, 101, 6, 1, NULL, 1, 7.000, '2026-10-04 09:00:00'),
    (607, 101, 7, 1, NULL, 1, 9.000, '2026-10-04 09:00:00'),
    (608, 101, 8, 1, NULL, 1, 11.000, '2026-10-04 09:00:00'),
    (609, 101, 9, 1, NULL, 1, 4.000, '2026-10-04 09:00:00'),
    (610, 101, 10, 1, NULL, 1, 6.000, '2026-10-04 09:00:00'),
    (611, 102, 1, 1, NULL, 1, 7.000, '2026-10-11 09:00:00'),
    (612, 102, 2, 1, NULL, 1, 9.000, '2026-10-11 09:00:00'),
    (613, 102, 3, 1, NULL, 1, 11.000, '2026-10-11 09:00:00'),
    (614, 102, 4, 1, NULL, 1, 4.000, '2026-10-11 09:00:00'),
    (615, 102, 5, 1, NULL, 1, 6.000, '2026-10-11 09:00:00'),
    (616, 102, 6, 1, NULL, 1, 8.000, '2026-10-11 09:00:00'),
    (617, 102, 7, 1, NULL, 1, 10.000, '2026-10-11 09:00:00'),
    (618, 102, 8, 1, NULL, 1, 12.000, '2026-10-11 09:00:00'),
    (619, 102, 9, 1, NULL, 1, 5.000, '2026-10-11 09:00:00'),
    (620, 102, 10, 1, NULL, 1, 7.000, '2026-10-11 09:00:00'),
    (621, 101, 1, 1, NULL, 1, 8.000, '2026-10-18 09:00:00'),
    (622, 101, 2, 1, NULL, 1, 10.000, '2026-10-18 09:00:00'),
    (623, 101, 3, 1, NULL, 1, 12.000, '2026-10-18 09:00:00'),
    (624, 101, 4, 1, NULL, 1, 5.000, '2026-10-18 09:00:00'),
    (625, 101, 5, 1, NULL, 1, 7.000, '2026-10-18 09:00:00'),
    (626, 101, 6, 1, NULL, 1, 9.000, '2026-10-18 09:00:00'),
    (627, 101, 7, 1, NULL, 1, 11.000, '2026-10-18 09:00:00'),
    (628, 101, 8, 1, NULL, 1, 4.000, '2026-10-18 09:00:00'),
    (629, 101, 9, 1, NULL, 1, 6.000, '2026-10-18 09:00:00'),
    (630, 101, 10, 1, NULL, 1, 8.000, '2026-10-18 09:00:00'),
    (631, 102, 1, 1, NULL, 1, 9.000, '2026-10-25 09:00:00'),
    (632, 102, 2, 1, NULL, 1, 11.000, '2026-10-25 09:00:00'),
    (633, 102, 3, 1, NULL, 1, 4.000, '2026-10-25 09:00:00'),
    (634, 102, 4, 1, NULL, 1, 6.000, '2026-10-25 09:00:00'),
    (635, 102, 5, 1, NULL, 1, 8.000, '2026-10-25 09:00:00'),
    (636, 102, 6, 1, NULL, 1, 10.000, '2026-10-25 09:00:00'),
    (637, 102, 7, 1, NULL, 1, 12.000, '2026-10-25 09:00:00'),
    (638, 102, 8, 1, NULL, 1, 5.000, '2026-10-25 09:00:00'),
    (639, 102, 9, 1, NULL, 1, 7.000, '2026-10-25 09:00:00'),
    (640, 102, 10, 1, NULL, 1, 9.000, '2026-10-25 09:00:00');

INSERT INTO seed_movement
SELECT 700 + 2 * shop_id + product_id - 101, product_id, shop_id, 2, NULL, 1,
       35 + MOD(shop_id + product_id, 5) * 2, '2026-09-01 08:00:00'
FROM shop CROSS JOIN product WHERE product_id IN (101, 102);

INSERT INTO seed_movement
SELECT l.stock_id, l.product_id, s.shop_id, l.warehouse_type_id, l.receipt_item_id, 0, l.quantity, s.sold_at
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id;

INSERT INTO seed_movement
SELECT 3000 + l.receipt_item_id, l.product_id, s.shop_id, l.warehouse_type_id, l.receipt_item_id, 2,
       l.quantity, s.returned_at
FROM seed_sale s JOIN seed_sale_line l ON l.receipt_id = s.receipt_id WHERE s.returned_at IS NOT NULL;

-- T2 проверяет остаток после каждого движения. Порядок важен и при одинаковом времени.
INSERT INTO stock_operation (stock_operation_id, product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
SELECT stock_operation_id, product_id, shop_id, warehouse_type_id, receipt_item_id,
       operation_type, quantity, operation_date
FROM seed_movement ORDER BY operation_date, operation_type DESC, stock_operation_id;

-- 50 завершённых сверок. На каждую приходится один оплаченный невозвращённый чек.
CREATE TEMPORARY TABLE seed_closed_receipt (
    receipt_id INT NOT NULL PRIMARY KEY,
    run_id CHAR(36) CHARACTER SET ascii COLLATE ascii_bin NOT NULL
) ENGINE=InnoDB;
INSERT INTO seed_closed_receipt
SELECT receipt_id, CONCAT('00000000-0000-4000-8000-', LPAD(receipt_id, 12, '0'))
FROM seed_sale WHERE receipt_id >= 1000 AND returned_at IS NULL ORDER BY receipt_id LIMIT 50;

INSERT INTO period_close (run_id, period_start, period_end, shop_id, mode, closed_at)
SELECT s.run_id, DATE(r.created_at), TIMESTAMP(DATE(r.created_at), '23:59:59'), r.shop_id,
       'POST', DATE(r.created_at) + INTERVAL 1 DAY
FROM seed_closed_receipt s JOIN receipt r ON r.receipt_id = s.receipt_id;

-- Границы выборки позволяют обновить чеки по первичному ключу при SQL_SAFE_UPDATES.
SELECT MIN(receipt_id), MAX(receipt_id)
INTO @seed_close_first, @seed_close_last
FROM seed_closed_receipt;

UPDATE receipt r
SET r.period_close_run_id = (
    SELECT s.run_id FROM seed_closed_receipt s WHERE s.receipt_id = r.receipt_id
)
WHERE r.receipt_id BETWEEN @seed_close_first AND @seed_close_last
  AND r.period_close_run_id IS NULL
  AND NOT EXISTS (SELECT 1 FROM sale_return v WHERE v.receipt_id = r.receipt_id);

INSERT INTO audit_log (run_id, event_time, receipt_id, event_level, event_code, message_text)
SELECT s.run_id, p.closed_at, IF(e.seq = 2, s.receipt_id, NULL), 'INFO', e.code, e.message
FROM seed_closed_receipt s JOIN period_close p ON p.run_id = s.run_id
CROSS JOIN (
    SELECT 1 AS seq, 'START' AS code, 'Открыта сверка учебного периода' AS message
    UNION ALL SELECT 2, 'RECEIPT_POSTED', 'Суммы оплаты, чека и строк совпали'
    UNION ALL SELECT 3, 'FINISH', 'Сверка завершена'
) e
ORDER BY s.receipt_id, e.seq;

DROP TEMPORARY TABLE seed_closed_receipt, seed_movement, seed_sale_line, seed_sale;
COMMIT;

-- Точные количества в таблицах после установки.
SELECT 'apartment' AS table_name, COUNT(*) AS row_count FROM apartment
UNION ALL
SELECT 'audit_log' AS table_name, COUNT(*) AS row_count FROM audit_log
UNION ALL
SELECT 'bank' AS table_name, COUNT(*) AS row_count FROM bank
UNION ALL
SELECT 'bonus_operation' AS table_name, COUNT(*) AS row_count FROM bonus_operation
UNION ALL
SELECT 'cash_operation' AS table_name, COUNT(*) AS row_count FROM cash_operation
UNION ALL
SELECT 'client' AS table_name, COUNT(*) AS row_count FROM client
UNION ALL
SELECT 'contact' AS table_name, COUNT(*) AS row_count FROM contact
UNION ALL
SELECT 'country' AS table_name, COUNT(*) AS row_count FROM country
UNION ALL
SELECT 'employee' AS table_name, COUNT(*) AS row_count FROM employee
UNION ALL
SELECT 'house' AS table_name, COUNT(*) AS row_count FROM house
UNION ALL
SELECT 'job_position' AS table_name, COUNT(*) AS row_count FROM job_position
UNION ALL
SELECT 'period_close' AS table_name, COUNT(*) AS row_count FROM period_close
UNION ALL
SELECT 'product' AS table_name, COUNT(*) AS row_count FROM product
UNION ALL
SELECT 'product_price' AS table_name, COUNT(*) AS row_count FROM product_price
UNION ALL
SELECT 'receipt' AS table_name, COUNT(*) AS row_count FROM receipt
UNION ALL
SELECT 'receipt_item' AS table_name, COUNT(*) AS row_count FROM receipt_item
UNION ALL
SELECT 'region' AS table_name, COUNT(*) AS row_count FROM region
UNION ALL
SELECT 'sale_return' AS table_name, COUNT(*) AS row_count FROM sale_return
UNION ALL
SELECT 'settlement' AS table_name, COUNT(*) AS row_count FROM settlement
UNION ALL
SELECT 'shop' AS table_name, COUNT(*) AS row_count FROM shop
UNION ALL
SELECT 'stock_operation' AS table_name, COUNT(*) AS row_count FROM stock_operation
UNION ALL
SELECT 'street' AS table_name, COUNT(*) AS row_count FROM street
UNION ALL
SELECT 'supplier' AS table_name, COUNT(*) AS row_count FROM supplier
UNION ALL
SELECT 'supplier_bank_account' AS table_name, COUNT(*) AS row_count FROM supplier_bank_account
UNION ALL
SELECT 'supplier_product' AS table_name, COUNT(*) AS row_count FROM supplier_product
UNION ALL
SELECT 'warehouse_type' AS table_name, COUNT(*) AS row_count FROM warehouse_type
ORDER BY table_name;

-- 07_tests.sql

-- Запуск после 04_schema.sql -> 06_logic.sql -> 05_data.sql, одним подключением.
-- Временный магазин получает все проводимые тестовые чеки. Его данные удаляются в конце.
-- Для Q1–Q3 отрицательный результат — пустая выдача или отбор без подходящих строк.
-- Негативные проверки перехватывают только ожидаемые коды. Любая другая ошибка прерывает запуск.
SET NAMES utf8mb4;
USE wine_retail;

DROP PROCEDURE IF EXISTS sp_test_finish;
DROP PROCEDURE IF EXISTS sp_test_run;
DROP PROCEDURE IF EXISTS sp_test_cleanup;
DROP PROCEDURE IF EXISTS sp_test_assert;
DROP TEMPORARY TABLE IF EXISTS workshop_results;
CREATE TEMPORARY TABLE workshop_results (
    seq INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    test_id VARCHAR(12) NOT NULL UNIQUE,
    result VARCHAR(4) NOT NULL,
    observation VARCHAR(255) NOT NULL
) ENGINE=MEMORY;

DELIMITER //

CREATE PROCEDURE sp_test_assert(IN test_code VARCHAR(12), IN ok BOOLEAN, IN detail VARCHAR(255))
BEGIN
    INSERT INTO workshop_results (test_id, result, observation)
    VALUES (test_code, IF(ok, 'PASS', 'FAIL'), detail);
END//

-- Очистка ограничена созданными этой сессией магазином и карточкой товара.
CREATE PROCEDURE sp_test_cleanup(IN fixture_shop INT, IN fixture_product INT)
BEGIN
    START TRANSACTION;
    DELETE l FROM audit_log l LEFT JOIN period_close p ON p.run_id = l.run_id
        LEFT JOIN receipt r ON r.receipt_id = l.receipt_id
        WHERE p.shop_id = fixture_shop OR r.shop_id = fixture_shop;
    DELETE b FROM bonus_operation b JOIN receipt r ON r.receipt_id = b.receipt_id WHERE r.shop_id = fixture_shop;
    CREATE TEMPORARY TABLE workshop_payment_ids AS
        SELECT cash_operation_id FROM receipt WHERE shop_id = fixture_shop;
    DELETE c FROM cash_operation c JOIN receipt r ON r.receipt_id = c.refund_receipt_id WHERE r.shop_id = fixture_shop;
    DELETE FROM stock_operation WHERE shop_id = fixture_shop;
    DELETE sr FROM sale_return sr JOIN receipt r ON r.receipt_id = sr.receipt_id WHERE r.shop_id = fixture_shop;
    DELETE ri FROM receipt_item ri JOIN receipt r ON r.receipt_id = ri.receipt_id WHERE r.shop_id = fixture_shop;
    DELETE FROM receipt WHERE shop_id = fixture_shop;
    DELETE FROM cash_operation WHERE cash_operation_id IN (SELECT cash_operation_id FROM workshop_payment_ids);
    DROP TEMPORARY TABLE workshop_payment_ids;
    DELETE FROM period_close WHERE shop_id = fixture_shop;
    DELETE FROM shop WHERE shop_id = fixture_shop;
    DELETE FROM product WHERE product_id = fixture_product;
    COMMIT;
END//

CREATE PROCEDURE sp_test_run()
BEGIN
    DECLARE fixture_shop, fixture_product INT DEFAULT NULL;
    DECLARE sku_token VARCHAR(64) DEFAULT CONCAT('TEST-', UUID());
    DECLARE fixture_at DATETIME DEFAULT '2026-11-27 12:00:00';
    DECLARE sold_at, basket_at, close_at DATETIME;
    DECLARE sale_id, discount_id, basket_id, refund_cash_id, incomplete_id, rejected_id INT;
    DECLARE sale_cash_id, discount_cash_id INT;
    DECLARE n, expected_error INT;
    DECLARE assertion_ok BOOLEAN;
    DECLARE err VARCHAR(128);
    DECLARE balance, old_balance DECIMAL(12,3);
    DECLARE sale_total, sale_bonus, paid_back, expected_revenue DECIMAL(12,2);
    DECLARE baseline JSON;
    DECLARE before_failure JSON;
    DECLARE basket JSON;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        CALL sp_test_cleanup(fixture_shop, fixture_product);
        RESIGNAL;
    END;

    SET baseline = JSON_ARRAY(
        (SELECT COUNT(*) FROM shop), (SELECT COUNT(*) FROM product), (SELECT COUNT(*) FROM receipt),
        (SELECT COUNT(*) FROM receipt_item), (SELECT COUNT(*) FROM stock_operation),
        (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM bonus_operation),
        (SELECT COUNT(*) FROM sale_return), (SELECT COUNT(*) FROM period_close),
        (SELECT COUNT(*) FROM receipt WHERE period_close_run_id IS NOT NULL),
        (SELECT COUNT(*) FROM audit_log));

    -- Q1+. Карта известна. Фильтр по полному номеру даёт её контакт с ведущими нулями.
    SELECT COUNT(*) INTO n FROM `client_card_contacts`
    WHERE `bonus_card_number` = '0099000001' AND `email` = 'customer-01@wine-retail.invalid';
    CALL sp_test_assert('Q1+', n = 1, 'Найдена одна карточка с ожидаемым контактом');

    -- Q1-. Несуществующий номер и покупатель без карты исключаются фильтром.
    SELECT COUNT(*) INTO n FROM `client_card_contacts` WHERE `bonus_card_number` IN ('0099009999', '0099000011');
    CALL sp_test_assert('Q1-', n = 0, 'По отсутствующим номерам запрос вернул 0 строк');

    -- Q2+. Для точки № 1 сравниваем выручку с независимой суммой чистых оплат.
    SELECT SUM(c.amount) INTO expected_revenue FROM cash_operation c JOIN receipt r ON r.cash_operation_id = c.cash_operation_id
    WHERE r.shop_id = 1 AND c.operation_type = 1
      AND NOT EXISTS (SELECT 1 FROM sale_return v WHERE v.receipt_id = r.receipt_id);
    SELECT COUNT(*) INTO n FROM `shop_sales_summary`
    WHERE `shop_id` = 1 AND `receipt_count` >= 5 AND `shop_revenue` = expected_revenue;
    CALL sp_test_assert('Q2+', n = 1, 'Порог пяти чеков пройден, выручка совпала с суммой чистых оплат');

    -- Q2-. При пороге 1000 чеков магазины не попадают в выборку.
    SELECT COUNT(*) INTO n FROM `shop_sales_summary` WHERE `receipt_count` >= 1000;
    CALL sp_test_assert('Q2-', n = 0, 'Магазинов с тысячей чеков нет');

    -- Q3+. Повторяем контрольную выборку для ALC-0001 по цене, запасу и продажам.
    SELECT COUNT(*) INTO n FROM `product_sales_summary`
    WHERE `sku` = 'ALC-0001' AND `current_price` = 799 AND `stock_quantity` = 90
      AND `total_revenue` = 7990 AND `sold_quantity` = 10 AND `receipt_count` = 7 AND `supplier_count` = 1;
    CALL sp_test_assert('Q3+', n = 1, 'ALC-0001: 799 руб., запас 90, 10 единиц в 7 чеках, выручка 7990 руб.');

    SELECT COUNT(*) INTO n FROM `product_sales_summary` WHERE `sku` = 'NO-SUCH-SKU';
    CALL sp_test_assert('Q3-', n = 0, 'Отсутствующий товар даёт пустой результат');

    -- P1+. Штат кассиров на дату, число и оклад сравниваются с учебными значениями.
    CALL sp_get_staff_roster('2026-11-01', 1, 1, @staff, @payroll);
    CALL sp_test_assert('P1+', @staff = 10 AND @payroll = 650000, '10 кассиров, фонд 650000 руб.');
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_get_staff_roster('2026-11-01', -1, 1, @staff, @payroll);
    END;
    CALL sp_test_assert('P1-', err = 'Указанная должность не найдена', 'Неизвестный код должности отклонён');

    INSERT INTO shop (name, apartment_id) VALUES (CONCAT('Учебное испытание ', sku_token), 1);
    SET fixture_shop = LAST_INSERT_ID();

    -- T1. Положительный ввод нормализуется, пустой получает конкретный SIGNAL.
    INSERT INTO product (name, sku, barcode) VALUES ('Товар для испытания T1', CONCAT('  ', LOWER(sku_token), '  '), ' 0000012345 ');
    SET fixture_product = LAST_INSERT_ID();
    -- Подзапросы вычисляем отдельно от CALL для совместимости с MariaDB.
    SELECT EXISTS(SELECT 1 FROM product WHERE product_id = fixture_product
        AND BINARY sku = BINARY UPPER(sku_token) AND barcode = '0000012345')
    INTO assertion_ok;
    CALL sp_test_assert('T1+', assertion_ok,
        'Артикул нормализован, нули штрихкода сохранены');
    SET err = NULL;
    BEGIN
        DECLARE EXIT HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        START TRANSACTION;
        INSERT INTO product (name, sku) VALUES ('Товар с пустым артикулом', '   ');
    END;
    ROLLBACK;
    CALL sp_test_assert('T1-', err = 'Укажите артикул товара', 'Пустой артикул отклонён T1');

    SET expected_error = 0;
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET expected_error = 1062;
        INSERT INTO product (name, sku) VALUES ('Повтор артикула', CONCAT(' ', LOWER(sku_token), ' '));
    END;
    ROLLBACK;
    CALL sp_test_assert('I-UNIQUE', expected_error = 1062, 'После нормализации второй такой артикул нарушает UNIQUE');

    INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date) VALUES
        (1, fixture_shop, 1, 1, 90, fixture_at - INTERVAL 1 DAY),
        (1, fixture_shop, 2, 1, 100, fixture_at - INTERVAL 1 DAY),
        (101, fixture_shop, 1, 1, 14, fixture_at - INTERVAL 1 DAY),
        (102, fixture_shop, 2, 1, 8, fixture_at - INTERVAL 1 DAY);

    -- T2+. Прямой расход 1 шт. из 90. Читаем остаток в транзакции и откатываем пробу.
    START TRANSACTION;
    INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date)
    VALUES (1, fixture_shop, 1, 3, 1, fixture_at);
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO balance
    FROM stock_operation WHERE product_id = 1 AND shop_id = fixture_shop AND warehouse_type_id = 1;
    ROLLBACK;
    CALL sp_test_assert('T2+', balance = 89, 'Расход 1 единицы был принят, остаток 89; проба отменена');

    -- T2-. Во втором складе достаточно запасов, но на выбранном не хватает одной единицы.
    SET err = NULL;
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date)
        VALUES (1, fixture_shop, 1, 3, 91, fixture_at);
    END;
    ROLLBACK;
    CALL sp_test_assert('T2-', err = 'Расход превышает остаток на выбранном складе', 'Запас соседнего склада не учитывается');

    -- P2+. Одна бутылка по 799 руб. с 3% бонусов. Проверяем выходные параметры и четыре связанных журнала.
    CALL sp_sell_item(fixture_shop, 1, 1, 1, 1, 1, fixture_at, 3, sale_id, sale_total, balance, sale_bonus);
    SELECT cash_operation_id INTO sale_cash_id FROM receipt WHERE receipt_id = sale_id;
    CALL sp_test_assert('P2+', sale_id IS NOT NULL AND sale_total = 799 AND balance = 89 AND sale_bonus = 23.97,
        'Оплата 799, остаток 89, бонус 23,97');
    SELECT COUNT(*) INTO n FROM receipt r JOIN receipt_item ri ON ri.receipt_id = r.receipt_id
    JOIN cash_operation c ON c.cash_operation_id = r.cash_operation_id AND c.operation_type = 1
    JOIN stock_operation s ON s.receipt_item_id = ri.receipt_item_id AND s.operation_type = 0
    JOIN bonus_operation b ON b.receipt_id = r.receipt_id AND b.operation_type = 1
    WHERE r.receipt_id = sale_id AND c.amount = r.total_amount AND r.total_amount = ri.total_amount
      AND ri.catalog_unit_price = 799 AND s.quantity = ri.quantity AND s.operation_date = r.created_at
      AND s.warehouse_type_id = ri.warehouse_type_id AND b.amount = 23.97;
    CALL sp_test_assert('I1', n = 1, 'Чек, строка, оплата, расход и бонус имеют ожидаемые связи и значения');

    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_sell_item(fixture_shop, 1, 1, 1, 999999, 1, fixture_at, 3, @unused, @amount, @left_qty, @bonus);
    END;
    CALL sp_test_assert('P2-', err = 'Расход превышает остаток на выбранном складе',
        'Продажа сверх остатка отклонена складским триггером');

    SET sold_at = fixture_at + INTERVAL 10 MINUTE, basket_at = fixture_at + INTERVAL 20 MINUTE,
        close_at = fixture_at + INTERVAL 30 MINUTE;
    SET before_failure = JSON_ARRAY((SELECT COUNT(*) FROM receipt), (SELECT COUNT(*) FROM receipt_item),
        (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM stock_operation), (SELECT COUNT(*) FROM bonus_operation));

    -- I2. Вторая строка корзины не проходит T2 после записи оплаты, первой строки и расхода.
    -- Сравниваем количества во всех затронутых таблицах с состоянием до вызова.
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_create_sale(fixture_shop, 1,
            JSON_ARRAY(JSON_OBJECT('product_id', 1, 'warehouse_type_id', 1, 'quantity', 1),
                       JSON_OBJECT('product_id', 102, 'warehouse_type_id', 2, 'quantity', 9)),
            1, basket_at, 3, @unused, @amount, @left_qty, @bonus);
    END;
    SELECT err = 'Расход превышает остаток на выбранном складе'
        AND before_failure = JSON_ARRAY((SELECT COUNT(*) FROM receipt), (SELECT COUNT(*) FROM receipt_item),
            (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM stock_operation), (SELECT COUNT(*) FROM bonus_operation))
    INTO assertion_ok;
    CALL sp_test_assert('I2', assertion_ok,
        'Поздний отказ второй позиции откатил все изменения P2');

    -- D2–D4. Скидка свыше 10% и скидка на алкоголь отклоняются без побочных записей.
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_sell_discounted_item(fixture_shop, 1, 101, 1, 2, 1, sold_at, 3, 10.01, @unused, @amount, @left_qty, @bonus);
    END;
    CALL sp_test_assert('D2', err = 'Некорректный процент скидки', 'Скидка 10,01% отклонена');
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_sell_discounted_item(fixture_shop, 1, 1, 1, 1, 1, sold_at, 3, 1, @unused, @amount, @left_qty, @bonus);
    END;
    CALL sp_test_assert('D3', err = 'Скидка превышает лимит товара', 'Карточка ALC-0001 допускает только полную цену');
    SELECT before_failure = JSON_ARRAY((SELECT COUNT(*) FROM receipt), (SELECT COUNT(*) FROM receipt_item),
        (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM stock_operation), (SELECT COUNT(*) FROM bonus_operation))
    INTO assertion_ok;
    CALL sp_test_assert('D4', assertion_ok,
        'Отклонённые скидки не создали учётные строки');

    -- T3+. Исправляем заголовок, читаем новую оплату и запись журнала.
    UPDATE receipt SET total_amount = 800 WHERE receipt_id = sale_id;
    SELECT EXISTS (SELECT 1 FROM cash_operation
        WHERE cash_operation_id = sale_cash_id AND operation_type = 1 AND amount = 800)
        AND EXISTS (SELECT 1 FROM audit_log WHERE receipt_id = sale_id AND event_code = 'CASH_SYNC')
    INTO assertion_ok;
    CALL sp_test_assert('T3+', assertion_ok,
        'Чек и оплата 800 руб., изменение зарегистрировано');
    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 3819, 4025 SET expected_error = 1;
        UPDATE receipt SET total_amount = -1 WHERE receipt_id = sale_id;
    END;
    SELECT expected_error = 1
        AND EXISTS (SELECT 1 FROM cash_operation WHERE cash_operation_id = sale_cash_id AND amount = 800)
    INTO assertion_ok;
    CALL sp_test_assert('T3-', assertion_ok,
        'CHECK отклонил отрицательную сумму; касса не изменилась');
    UPDATE receipt SET total_amount = 799 WHERE receipt_id = sale_id;

    -- P3+. Проверяем чек на 799 руб. в режиме расчёта без изменения его статуса.
    CALL sp_close_period(fixture_at, fixture_at, fixture_shop, 1, 1, 'PREVIEW',
        @nr, @nl, @sum, @adj, @errors, @warn);
    SELECT @nr = 1 AND @nl = 1 AND @sum = 799 AND @adj = 0 AND @errors = 0 AND @warn = 0
        AND EXISTS (SELECT 1 FROM receipt WHERE receipt_id = sale_id AND period_close_run_id IS NULL)
    INTO assertion_ok;
    CALL sp_test_assert('P3+', assertion_ok,
        'Расчёт дал 1 чек и 799 руб. и оставил чек открытым');

    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_close_period(fixture_at, fixture_at, fixture_shop, NULL, NULL, 'OTHER',
            @nr, @nl, @sum, @adj, @errors, @warn);
    END;
    CALL sp_test_assert('P3-', err = 'Режим должен быть PREVIEW или POST', 'Неизвестный режим отклонён');

    -- I3. Имитируем расхождение импорта. Исходные суммы читаются из журнала.
    UPDATE receipt SET total_amount = 800 WHERE receipt_id = sale_id;
    UPDATE cash_operation SET amount = 790 WHERE cash_operation_id = sale_cash_id AND operation_type = 1;
    UPDATE receipt_item SET total_amount = 801 WHERE receipt_id = sale_id;
    UPDATE bonus_operation SET amount = 20 WHERE receipt_id = sale_id AND operation_type = 1;
    CALL sp_close_period(fixture_at, fixture_at, fixture_shop, NULL, NULL, 'POST',
        @nr, @nl, @sum, @adj, @errors, @warn);
    SELECT @nr = 1 AND @nl = 1 AND @sum = 799 AND @adj = 12 AND @errors = 0 AND @warn = 2
        AND EXISTS (SELECT 1 FROM closed_sale_items WHERE receipt_id = sale_id AND calculated_line_amount = 799
            AND recorded_line_amount = 801 AND recorded_receipt_amount = 800 AND recorded_cash_amount = 790)
        AND EXISTS (SELECT 1 FROM receipt_item WHERE receipt_id = sale_id AND total_amount = 799)
        AND EXISTS (SELECT 1 FROM receipt r JOIN audit_log a ON a.run_id = r.period_close_run_id
            AND a.receipt_id = r.receipt_id AND a.event_code = 'RECEIPT_POSTED'
            WHERE r.receipt_id = sale_id AND r.total_amount = 799 AND a.details IS NOT NULL)
        AND EXISTS (SELECT 1 FROM cash_operation WHERE cash_operation_id = sale_cash_id AND operation_type = 1 AND amount = 799)
        AND EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id = sale_id AND operation_type = 3 AND amount = 3.97)
    INTO assertion_ok;
    CALL sp_test_assert('I3', assertion_ok,
        'Журнал сохранил исходные суммы. Итог чека, строки, оплаты и бонусов исправлен');

    CALL sp_close_period(fixture_at, fixture_at, fixture_shop, NULL, NULL, 'POST',
        @nr, @nl, @sum, @adj, @errors, @warn);
    SELECT @nr = 0 AND @errors = 0 AND @warn = 1
        AND (SELECT COUNT(*) FROM closed_sale_items WHERE receipt_id = sale_id) = 1
        AND EXISTS (SELECT 1 FROM audit_log WHERE receipt_id = sale_id AND event_code = 'ALREADY_REGISTERED')
    INTO assertion_ok;
    CALL sp_test_assert('I4', assertion_ok,
        'Повторное проведение зарегистрировало предупреждение, правки не продублировались');

    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET expected_error = expected_error + 1;
        UPDATE receipt SET period_close_run_id = NULL WHERE receipt_id = sale_id;
        INSERT INTO receipt_item (receipt_id, product_id, warehouse_type_id, quantity, catalog_unit_price, total_amount)
        VALUES (sale_id, 1, 1, 1, 799, 799);
    END;
    SELECT expected_error = 2
        AND (SELECT COUNT(*) FROM closed_sale_items WHERE receipt_id = sale_id) = 1
    INTO assertion_ok;
    CALL sp_test_assert('I-CLOSE-LOCK', assertion_ok,
        'Проведение сохранилось, добавление позиции в закрытый чек отклонено');


    -- I5, I7. Отдельно проверяем ссылку на поставщика и запрет второй оплаты.
    START TRANSACTION;
    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1452 SET expected_error = 1452;
        INSERT INTO supplier_product (supplier_id, product_id) VALUES (-1, 1);
    END;
    CALL sp_test_assert('I5', expected_error = 1452, 'Внешний ключ отклонил отсутствующего поставщика');
    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1062 SET expected_error = 1062;
        INSERT INTO receipt (employee_id, cash_operation_id, shop_id, created_at, total_amount)
        VALUES (1, sale_cash_id, fixture_shop, fixture_at, 799);
    END;
    CALL sp_test_assert('I7', expected_error = 1062, 'Уникальный ключ исключает общую оплату двух чеков');
    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1452 SET expected_error = 1452;
        INSERT INTO cash_operation (refund_receipt_id, operation_type, amount, basis, operation_date)
        VALUES (sale_id, 0, 799, 'Выплата без возврата', fixture_at);
    END;
    CALL sp_test_assert('I-REFUND-FK', expected_error = 1452, 'Внешний ключ отклонил выплату без возврата');

    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 3819, 4025 SET expected_error = expected_error + 1;
        INSERT INTO contact (phone_number) VALUES ('+0-000-000-00-98');
        INSERT INTO contact (client_id, employee_id, phone_number) VALUES (1, 1, '+0-000-000-00-99');
        INSERT INTO contact (client_id) VALUES (1);
        UPDATE product SET max_discount_percent = 11 WHERE product_id = fixture_product;
    END;
    ROLLBACK;
    CALL sp_test_assert('I8', expected_error = 4, 'CHECK отклонил трёх неверных владельцев/каналы контакта и скидку вне предела');

    SET err = NULL;
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date)
        VALUES (1, fixture_shop, 1, 1, 1, fixture_at - INTERVAL 1 SECOND);
    END;
    ROLLBACK;
    CALL sp_test_assert('I-STOCKTIME', err = 'Движение датировано раньше последней операции этого склада',
        'Запись задним числом в учтённый склад отклонена');

    SET err = NULL;
    START TRANSACTION;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        INSERT INTO stock_operation
            (product_id, shop_id, warehouse_type_id, receipt_item_id, operation_type, quantity, operation_date)
        SELECT 2, fixture_shop, 1, receipt_item_id, 0, 1, fixture_at
        FROM receipt_item WHERE receipt_id = sale_id;
    END;
    ROLLBACK;
    CALL sp_test_assert('I-STOCKLINK', err = 'Движение не соответствует строке чека или возврату',
        'Нельзя связать строку одного артикула с движением другого');

    -- Вызов внутри транзакции должен сохранить возможность её отката вызывающей стороной.
    START TRANSACTION;
    UPDATE product SET description = 'Временная запись' WHERE product_id = fixture_product;
    SET expected_error = 0;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 1568 SET expected_error = 1568;
        CALL sp_sell_item(fixture_shop, 1, 1, 1, 1, NULL, fixture_at, 0, @unused, @amount, @left_qty, @bonus);
    END;
    ROLLBACK;
    SELECT expected_error = 1568 AND EXISTS (SELECT 1 FROM product
        WHERE product_id = fixture_product AND description IS NULL)
    INTO assertion_ok;
    CALL sp_test_assert('I-TXN', assertion_ok,
        'Вызов P2 не зафиксировал внешнюю транзакцию');

    -- D1 и D5. Цена снимка 390 руб. при 10%, две штуки. Проверяем оплату, количество, бонус и расчёт P3.
    CALL sp_sell_discounted_item(fixture_shop, 1, 101, 1, 2, 1, sold_at, 3, 10,
        discount_id, sale_total, balance, sale_bonus);
    SELECT cash_operation_id INTO discount_cash_id FROM receipt WHERE receipt_id = discount_id;
    SELECT sale_total = 702 AND balance = 12 AND sale_bonus = 21.06
        AND EXISTS (SELECT 1 FROM receipt_item WHERE receipt_id = discount_id
            AND catalog_unit_price = 390 AND discount_percent = 10 AND total_amount = 702)
    INTO assertion_ok;
    CALL sp_test_assert('D1', assertion_ok,
        'Два штопора: скидка 78 руб., оплата 702 руб., остаток 12, бонус 21,06');
    CALL sp_close_period(sold_at, sold_at, fixture_shop, NULL, 3, 'PREVIEW',
        @nr, @nl, @sum, @adj, @errors, @warn);
    CALL sp_test_assert('D5', @nr = 1 AND @nl = 1 AND @sum = 702 AND @adj = 0 AND @errors = 0,
        'Закрытие применило историческую скидку и фильтр второго поставщика');

    -- R1. Задержка оплаты, возврат раньше даты оплаты отклонён.
    UPDATE cash_operation SET operation_date = sold_at + INTERVAL 2 MINUTE WHERE cash_operation_id = discount_cash_id AND operation_type = 1;
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_refund_sale(discount_id, 1, sold_at + INTERVAL 1 MINUTE, 'Проверка', refund_cash_id, paid_back);
    END;
    UPDATE cash_operation SET operation_date = sold_at WHERE cash_operation_id = discount_cash_id AND operation_type = 1;
    SELECT err = 'До возврата требуется сверить чек и оплату'
        AND NOT EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = discount_id)
    INTO assertion_ok;
    CALL sp_test_assert('R1', assertion_ok,
        'До фактического момента оплаты выплата отклонена');

    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_refund_sale(discount_id, 1, sold_at + INTERVAL 1 MINUTE, '  ', refund_cash_id, paid_back);
    END;
    CALL sp_test_assert('R2', err = 'Укажите основание возврата (1–255 знаков)', 'Пустое основание отклонено');

    -- R3. Нулевое по итогу движение после попытки возврата вызывает поздний отказ T2.
    -- Если откат полный, у чека нет выплаты, прихода, сторно и заголовка возврата.
    INSERT INTO stock_operation (product_id, shop_id, warehouse_type_id, operation_type, quantity, operation_date) VALUES
        (101, fixture_shop, 1, 3, 1, sold_at + INTERVAL 4 MINUTE),
        (101, fixture_shop, 1, 1, 1, sold_at + INTERVAL 4 MINUTE);
    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_refund_sale(discount_id, 1, sold_at + INTERVAL 3 MINUTE, 'Проверка отката', refund_cash_id, paid_back);
    END;
    SELECT err = 'Движение датировано раньше последней операции этого склада'
        AND NOT EXISTS (SELECT 1 FROM sale_return WHERE receipt_id = discount_id)
        AND NOT EXISTS (SELECT 1 FROM cash_operation WHERE refund_receipt_id = discount_id AND operation_type = 0)
        AND NOT EXISTS (SELECT 1 FROM sale_return_item WHERE receipt_id = discount_id)
        AND NOT EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id = discount_id AND operation_type = 0)
    INTO assertion_ok;
    CALL sp_test_assert('R3', assertion_ok,
        'Поздняя ошибка складского прихода отменила весь возврат');

    -- R4–R5. Возврат проведён после последнего движения. Сверяем платёж, пару складских операций и бонусы.
    CALL sp_refund_sale(discount_id, 1, sold_at + INTERVAL 5 MINUTE, 'Штопор не подошёл', refund_cash_id, paid_back);
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO balance
    FROM stock_operation WHERE shop_id = fixture_shop AND product_id = 101 AND warehouse_type_id = 1;
    SELECT paid_back = 702 AND balance = 14
        AND EXISTS (SELECT 1 FROM sale_return_item WHERE receipt_id = discount_id AND product_id = 101)
        AND EXISTS (SELECT 1 FROM cash_operation WHERE cash_operation_id = refund_cash_id AND amount = 702
                    AND operation_type = 0 AND refund_receipt_id = discount_id)
    INTO assertion_ok;
    CALL sp_test_assert('R4', assertion_ok,
        'Выплата 702 руб.; две единицы приняты на исходный склад, остаток вновь 14');
    SELECT (SELECT COUNT(*) FROM bonus_operation WHERE receipt_id = discount_id) = 2
        AND (SELECT SUM(IF(operation_type = 0, -amount, amount)) FROM bonus_operation WHERE receipt_id = discount_id) = 0
    INTO assertion_ok;
    CALL sp_test_assert('R5', assertion_ok,
        'Списано ровно 21,06 бонуса, итог по чеку 0');

    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        CALL sp_refund_sale(discount_id, 1, sold_at + INTERVAL 5 MINUTE, 'Повтор', @unused, @amount);
    END;
    SELECT err = 'По этому чеку уже проведён возврат'
        AND (SELECT COUNT(*) FROM cash_operation WHERE refund_receipt_id = discount_id AND operation_type = 0) = 1
    INTO assertion_ok;
    CALL sp_test_assert('R6', assertion_ok,
        'Повторный возврат отклонён, выплата осталась одна');
    CALL sp_close_period(sold_at, sold_at, fixture_shop, NULL, NULL, 'PREVIEW',
        @nr, @nl, @sum, @adj, @errors, @warn);
    CALL sp_test_assert('R7', @nr = 0 AND @sum = 0 AND @adj = 0 AND @errors = 0, 'Возвращённый чек исключён из сверки продаж');

    SET err = NULL;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' GET DIAGNOSTICS CONDITION 1 err = MESSAGE_TEXT;
        UPDATE receipt SET total_amount = 703 WHERE receipt_id = discount_id;
    END;
    SELECT err = 'По чеку проведён возврат, исправление запрещено'
        AND (SELECT COUNT(*) FROM cash_operation WHERE cash_operation_id IN (discount_cash_id, refund_cash_id) AND amount = 702) = 2
    INTO assertion_ok;
    CALL sp_test_assert('R9', assertion_ok,
        'T3 защищает возвращённый чек, обе кассовые записи сохранены');

    -- B1. В одной корзине два товара с разных складов. Продажа без карты не начисляет бонус.
    SET basket = JSON_ARRAY(JSON_OBJECT('product_id', 1, 'warehouse_type_id', 1, 'quantity', 1),
                           JSON_OBJECT('product_id', 102, 'warehouse_type_id', 2, 'quantity', 2, 'discount_percent', 5));
    CALL sp_create_sale(fixture_shop, 1, basket, 11, basket_at, 3, basket_id, sale_total, balance, sale_bonus);
    SELECT sale_total = 1274 AND balance IS NULL AND sale_bonus = 0
        AND (SELECT COUNT(*) FROM receipt_item WHERE receipt_id = basket_id) = 2
        AND (SELECT COUNT(*) FROM stock_operation s JOIN receipt_item ri ON ri.receipt_item_id = s.receipt_item_id
             WHERE ri.receipt_id = basket_id AND s.operation_type = 0 AND s.warehouse_type_id = ri.warehouse_type_id) = 2
        AND NOT EXISTS (SELECT 1 FROM bonus_operation WHERE receipt_id = basket_id)
    INTO assertion_ok;
    CALL sp_test_assert('B1', assertion_ok,
        'Две позиции из разных складов, оплата 1274 руб. и 0 бонусов у клиента без карты');
    SELECT EXISTS (SELECT 1 FROM `shop_sales_summary` WHERE `shop_id` = fixture_shop
        AND `receipt_count` = 2 AND `shop_revenue` = 2073 AND `sold_quantity` = 4)
    INTO assertion_ok;
    CALL sp_test_assert('Q2B', assertion_ok,
        'В выручке чек с двумя строками учтён единожды, возвращённый чек исключён');

    CALL sp_refund_sale(basket_id, 1, basket_at + INTERVAL 1 MINUTE, 'Возврат корзины', refund_cash_id, paid_back);
    SELECT paid_back = 1274
        AND (SELECT COUNT(*) FROM sale_return_item WHERE receipt_id = basket_id) = 2
        AND (SELECT COUNT(*) FROM stock_operation s JOIN receipt_item ri ON ri.receipt_item_id = s.receipt_item_id
             WHERE ri.receipt_id = basket_id AND s.operation_type = 2 AND s.warehouse_type_id = ri.warehouse_type_id
                   AND s.quantity = ri.quantity) = 2
        AND EXISTS (SELECT 1 FROM `shop_sales_summary` WHERE `shop_id` = fixture_shop AND `receipt_count` = 1)
    INTO assertion_ok;
    CALL sp_test_assert('R8', assertion_ok,
        'Одна выплата по корзине, два прихода на исходные склады, выручка уменьшилась');

    -- S1–S2. Имитируем импорт двух оплаченных чеков без движений.
    -- Первый склад имеет запас для восстановления, на втором товар никогда не поступал.
    INSERT INTO cash_operation (operation_type, amount, basis, operation_date) VALUES (1, 799, 'Проверочная оплата', close_at);
    INSERT INTO receipt (employee_id, cash_operation_id, shop_id, created_at, total_amount)
    VALUES (1, LAST_INSERT_ID(), fixture_shop, close_at, 799);
    SET incomplete_id = LAST_INSERT_ID();
    INSERT INTO cash_operation (operation_type, amount, basis, operation_date) VALUES (1, 749, 'Проверочная оплата', close_at);
    INSERT INTO receipt (employee_id, cash_operation_id, shop_id, created_at, total_amount)
    VALUES (1, LAST_INSERT_ID(), fixture_shop, close_at, 749);
    SET rejected_id = LAST_INSERT_ID();
    INSERT INTO receipt_item (receipt_id, product_id, warehouse_type_id, quantity, catalog_unit_price, total_amount) VALUES
        (incomplete_id, 1, 1, 1, 799, 799), (rejected_id, 2, 1, 1, 749, 749);
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO old_balance
    FROM stock_operation WHERE shop_id = fixture_shop AND product_id = 1 AND warehouse_type_id = 1;
    CALL sp_close_period(close_at, close_at, fixture_shop, NULL, NULL, 'PREVIEW',
        @nr, @nl, @sum, @adj, @errors, @warn);
    SELECT @nr = 2 AND @errors = 0 AND @warn = 2
        AND NOT EXISTS (SELECT 1 FROM stock_operation s JOIN receipt_item ri ON ri.receipt_item_id = s.receipt_item_id
            WHERE ri.receipt_id IN (incomplete_id, rejected_id))
    INTO assertion_ok;
    CALL sp_test_assert('S1', assertion_ok,
        'В режиме расчёта недостающие движения выявлены без записи расхода');

    CALL sp_close_period(close_at, close_at, fixture_shop, NULL, NULL, 'POST',
        @nr, @nl, @sum, @adj, @errors, @warn);
    SELECT SUM(IF(operation_type IN (1, 2), quantity, -quantity)) INTO balance
    FROM stock_operation WHERE shop_id = fixture_shop AND product_id = 1 AND warehouse_type_id = 1;
    SELECT @nr = 1 AND @sum = 799 AND @errors = 1 AND @warn = 1 AND balance = old_balance - 1
        AND EXISTS (SELECT 1 FROM receipt WHERE receipt_id = incomplete_id AND period_close_run_id IS NOT NULL)
        AND EXISTS (SELECT 1 FROM receipt WHERE receipt_id = rejected_id AND period_close_run_id IS NULL)
        AND NOT EXISTS (SELECT 1 FROM stock_operation s JOIN receipt_item ri ON ri.receipt_item_id = s.receipt_item_id
                         WHERE ri.receipt_id = rejected_id)
        AND EXISTS (SELECT 1 FROM audit_log WHERE receipt_id = rejected_id AND event_code = 'RECEIPT_REJECTED')
    INTO assertion_ok;
    CALL sp_test_assert('S2', assertion_ok,
        'Проведён точный расход первого чека; у второго ошибка и нет частичной записи');

    CALL sp_test_cleanup(fixture_shop, fixture_product);
    SET fixture_shop = NULL, fixture_product = NULL;
    SELECT baseline = JSON_ARRAY(
        (SELECT COUNT(*) FROM shop), (SELECT COUNT(*) FROM product), (SELECT COUNT(*) FROM receipt),
        (SELECT COUNT(*) FROM receipt_item), (SELECT COUNT(*) FROM stock_operation),
        (SELECT COUNT(*) FROM cash_operation), (SELECT COUNT(*) FROM bonus_operation),
        (SELECT COUNT(*) FROM sale_return), (SELECT COUNT(*) FROM period_close),
        (SELECT COUNT(*) FROM receipt WHERE period_close_run_id IS NOT NULL),
        (SELECT COUNT(*) FROM audit_log))
    INTO assertion_ok;
    CALL sp_test_assert('I6', assertion_ok,
        'Все данные испытаний удалены; количества исходных строк восстановлены');
END//

CREATE PROCEDURE sp_test_finish()
BEGIN
    DECLARE v_total, v_failed INT;
    SELECT COUNT(*), COALESCE(SUM(result = 'FAIL'), 0) INTO v_total, v_failed FROM workshop_results;
    IF v_total = 0 OR v_failed > 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Проверки БД не пройдены. См. протокол.';
    END IF;
END//

DELIMITER ;

CALL sp_test_run();
SELECT test_id, result, observation FROM workshop_results ORDER BY seq;
SELECT COUNT(*) AS tests, SUM(result = 'PASS') AS passed, SUM(result = 'FAIL') AS failed FROM workshop_results;
DROP PROCEDURE sp_test_run;
DROP PROCEDURE sp_test_cleanup;
DROP PROCEDURE sp_test_assert;
CALL sp_test_finish();
DROP PROCEDURE sp_test_finish;
DROP TEMPORARY TABLE workshop_results;
