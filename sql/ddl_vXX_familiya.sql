-- Создаём схему
CREATE SCHEMA pharmacy;

-- Переходим в созданную схему
SET search_path TO pharmacy;

-- 1. СОЗДАНИЕ ТАБЛИЦ С ИСХОДНЫМИ ОГРАНИЧЕНИЯМИ
-- Таблица "Препараты"
CREATE TABLE medicine (
    medicine_id    integer GENERATED ALWAYS AS IDENTITY,
    medicine_code  varchar(20)  NOT NULL,
    name           varchar(200) NOT NULL,
    dosage_form    varchar(100) NOT NULL,
    prescription   boolean      NOT NULL DEFAULT FALSE,

    CONSTRAINT pk_medicine PRIMARY KEY (medicine_id),
    CONSTRAINT uq_medicine_code UNIQUE (medicine_code),
    CONSTRAINT chk_medicine_name_not_blank CHECK (btrim(name) <> ''),
    CONSTRAINT chk_medicine_dosage_not_blank CHECK (btrim(dosage_form) <> '')
);

-- Таблица "Партии"
CREATE TABLE medicine_batch (
    batch_id         integer GENERATED ALWAYS AS IDENTITY,
    medicine_id      integer       NOT NULL,
    batch_number     varchar(50)   NOT NULL,
    production_date  date          NOT NULL,
    expiry_date      date          NOT NULL,
    purchase_price   numeric(10,2) NOT NULL,

    CONSTRAINT pk_medicine_batch PRIMARY KEY (batch_id),
    CONSTRAINT uq_batch_medicine_number UNIQUE (medicine_id, batch_number),
    CONSTRAINT fk_batch_medicine FOREIGN KEY (medicine_id)
        REFERENCES medicine (medicine_id) ON DELETE RESTRICT,
    CONSTRAINT chk_batch_price_nonnegative CHECK (purchase_price >= 0),
    CONSTRAINT chk_batch_expiry_after_production CHECK (expiry_date >= production_date)
);

-- Таблица "Продажи"
CREATE TABLE sale (
    sale_id         integer GENERATED ALWAYS AS IDENTITY,
    receipt_number  varchar(30) NOT NULL,
    sale_date       date        NOT NULL,
    comment         varchar(500),

    CONSTRAINT pk_sale PRIMARY KEY (sale_id),
    CONSTRAINT uq_sale_receipt_number UNIQUE (receipt_number)
);

-- Таблица "Строки продаж"
CREATE TABLE sale_item (
    sale_item_id    integer GENERATED ALWAYS AS IDENTITY,
    sale_id         integer       NOT NULL,
    batch_id        integer       NOT NULL,
    quantity        integer       NOT NULL,
    unit_sale_price numeric(10,2) NOT NULL,

    CONSTRAINT pk_sale_item PRIMARY KEY (sale_item_id),
    CONSTRAINT uq_sale_item_sale_batch UNIQUE (sale_id, batch_id),
    CONSTRAINT fk_sale_item_sale FOREIGN KEY (sale_id)
        REFERENCES sale (sale_id) ON DELETE CASCADE,
    CONSTRAINT fk_sale_item_batch FOREIGN KEY (batch_id)
        REFERENCES medicine_batch (batch_id) ON DELETE RESTRICT,
    CONSTRAINT chk_sale_item_quantity_positive CHECK (quantity > 0),
    CONSTRAINT chk_sale_item_price_nonnegative CHECK (unit_sale_price >= 0)
);

-- 2. ВНЕСЕНИЕ КОРРЕКТНЫХ ДАННЫХ
-- Препараты
INSERT INTO medicine (medicine_code, name, dosage_form, prescription)
VALUES ('MED-001', 'Амоксициллин', 'таблетки 500 мг', TRUE);

INSERT INTO medicine (medicine_code, name, dosage_form)
VALUES ('MED-002', 'Парацетамол', 'таблетки 500 мг');

SELECT * FROM pharmacy.medicine;

-- Партии (medicine_id = 1 и 2)
INSERT INTO medicine_batch
    (medicine_id, batch_number, production_date, expiry_date, purchase_price)
VALUES
    (1, 'B-2024-01', DATE '2024-01-10', DATE '2026-01-10', 120.50),
    (2, 'B-2024-02', DATE '2024-03-05', DATE '2027-03-05',  45.00);

SELECT * FROM pharmacy.medicine_batch;

-- Продажи (у второй комментарий не заполнен — допустимый пропуск)
INSERT INTO sale (receipt_number, sale_date, comment)
VALUES ('R-0001', DATE '2024-06-01', 'Покупка по рецепту');

INSERT INTO sale (receipt_number, sale_date)
VALUES ('R-0002', DATE '2024-06-02');

SELECT * FROM pharmacy.sale;

-- Строки продаж
INSERT INTO sale_item (sale_id, batch_id, quantity, unit_sale_price)
VALUES
    (1, 1, 2, 250.00),
    (2, 2, 5,  80.00);

SELECT * FROM pharmacy.sale_item;

-- 3. ИЗМЕНЕНИЕ СТРУКТУРЫ (ALTER TABLE)
-- 3.1. Добавляем препарату необязательное описание условий хранения
ALTER TABLE medicine
    ADD COLUMN storage_conditions varchar(500);

-- 3.2. Переименовываем наименование препарата в medicine_name
ALTER TABLE medicine
    RENAME COLUMN name TO medicine_name;

-- 3.3. Расширяем тип закупочной цены до numeric(12,2)
ALTER TABLE medicine_batch
    ALTER COLUMN purchase_price TYPE numeric(12,2);

-- 3.4. Добавляем именованное временное ограничение: количество <= 100
ALTER TABLE sale_item
    ADD CONSTRAINT chk_sale_item_quantity_max100 CHECK (quantity <= 100);

-- 3.5. Удаляем временное ограничение по имени
ALTER TABLE sale_item
    DROP CONSTRAINT chk_sale_item_quantity_max100;


-- 4. КОНТРОЛЬНЫЕ ДЕЙСТВИЯ (закомментированы)
-- 4.1. Проверяемое правило: необязательное поле comment может быть NULL.
-- Ожидаемый результат: команда выполняется успешно.
-- INSERT INTO sale (receipt_number, sale_date)
-- VALUES ('R-0003', DATE '2024-06-03');

-- 4.2. Проверяемое правило: medicine_code уникален (uq_medicine_code).
-- Ожидаемый результат: ошибка нарушения уникальности.
-- INSERT INTO medicine (medicine_code, medicine_name, dosage_form)
-- VALUES ('MED-001', 'Дубликат', 'таблетки');

-- 4.3. Проверяемое правило: medicine_name обязателен (NOT NULL).
-- Ожидаемый результат: ошибка NOT NULL.
-- INSERT INTO medicine (medicine_code, medicine_name, dosage_form)
-- VALUES ('MED-003', NULL, 'таблетки');

-- 4.4. Проверяемое правило: цена продажи неотрицательна
--      (chk_sale_item_price_nonnegative).
-- Ожидаемый результат: ошибка CHECK.
-- INSERT INTO sale_item (sale_id, batch_id, quantity, unit_sale_price)
-- VALUES (1, 2, 1, -10.00);

-- 4.5. Проверяемое правило: срок годности не раньше производства
--      (chk_batch_expiry_after_production).
-- Ожидаемый результат: ошибка CHECK.
-- INSERT INTO medicine_batch
--     (medicine_id, batch_number, production_date, expiry_date, purchase_price)
-- VALUES (1, 'B-2024-99', DATE '2024-05-01', DATE '2024-04-01', 100.00);

-- 4.6. Проверяемое правило: ссылка на существующую партию
--      (fk_sale_item_batch).
-- Ожидаемый результат: ошибка внешнего ключа.
-- INSERT INTO sale_item (sale_id, batch_id, quantity, unit_sale_price)
-- VALUES (1, 999, 1, 100.00);



-- 5. УДАЛЕНИЕ ТАБЛИЦ 
-- DROP TABLE sale_item;
-- DROP TABLE sale;
-- DROP TABLE medicine_batch;
-- DROP TABLE medicine;
-- DROP SCHEMA pharmacy;
