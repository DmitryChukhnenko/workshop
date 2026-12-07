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

