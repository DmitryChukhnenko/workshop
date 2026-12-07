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

