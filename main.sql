
-- Database for the store
CREATE DATABASE general_store;

-- connecting to the database "postgres"
\connect general_store

CREATE TABLE customers(
    --same as  id BIGINT AUTO_INCREMENT PRIMARY KEY in mysql
    customer_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    fullname VARCHAR(100) NOT NULL,
        -- checks if the give string is numeric
    phone_number VARCHAR(25) NOT NULL UNIQUE CHECK(phone_number ~ '^[0-9]+$'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


CREATE TABLE products(
    product_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_name VARCHAR(150) NOT NULL,
    -- bigest value expected to rescive for any given products
    barcode VARCHAR(48)  CHECK(barcode IS NULL OR barcode ~ '^[0-9]+$'),

    -- NOTE: max value 2,147,483,647 . expexted to have the vaule div by 100 since ,
    --          all the price have at least 3 zeros in commen
    price INT NOT NULL,
    bought_price INT NOT NULL,

    category VARCHAR(100),

    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);



CREATE TABLE storage(

    product_id BIGINT PRIMARY KEY
        REFERENCES products(product_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    quantity BIGINT NOT NULL CHECK (quantity>=0)

);


CREATE TABLE receipts(
    receipt_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id INT NOT NULL
        REFERENCES customers(customer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,
    total_receipt_price BIGINT NOT NULL CHECK (total_receipt_price >= 0),
    receipt_date TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE order_items(
    order_item_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    receipt_id BIGINT NOT NULL
        REFERENCES receipts(receipt_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    product_id BIGINT NOT NULL
        REFERENCES products(product_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    products_quantity INT NOT NULL
        CHECK(products_quantity > 0),

    unit_price INT NOT NULL
        CHECK(unit_price >= 0),

    total_price BIGINT GENERATED ALWAYS AS
        (unit_price::BIGINT * products_quantity) STORED,

    UNIQUE(receipt_id, product_id)
);


CREATE INDEX index_prodect_name ON products (product_name);
CREATE INDEX index_prodect_barcode ON products (barcode);

-- Customer purchase history
CREATE INDEX idx_receipts_customer_id
ON receipts(customer_id);

-- Find order items by product
CREATE INDEX idx_order_items_product_id
ON order_items(product_id);

-- Find receipts by date
CREATE INDEX idx_receipts_date
ON receipts(receipt_date);