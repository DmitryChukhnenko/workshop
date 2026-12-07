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

-- Возврат имеет собственный номер; на исходный чек допускается один полный возврат.
CREATE TABLE sale_return (
    sale_return_id INT NOT NULL AUTO_INCREMENT COMMENT 'Первичный ключ',
    receipt_id INT NOT NULL COMMENT 'Исходный чек',
    employee_id INT NOT NULL,
    reason VARCHAR(255) NOT NULL,
    PRIMARY KEY (sale_return_id),
    UNIQUE KEY uq_sale_return_receipt (receipt_id),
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
