
CREATE OR REPLACE FUNCTION create_product(
    p_product_name VARCHAR(150),
    p_barcode VARCHAR(48),
    p_price INT,
    p_bought_price INT,
    p_category VARCHAR(100)
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    new_product_id BIGINT;
BEGIN
    INSERT INTO products (
        product_name,
        barcode,
        price,
        bought_price,
        category
    )
    VALUES (
        p_product_name,
        p_barcode,
        p_price,
        p_bought_price,
        p_category
    )
    RETURNING product_id INTO new_product_id;

    INSERT INTO storage (
        product_id,
        quantity
    )
    VALUES (
        new_product_id,
        0
    );

    RETURN new_product_id;
END;
$$;


-- =====================================================
-- 2. GET ONE PRODUCT
-- Returns product information + stock quantity
-- =====================================================

CREATE OR REPLACE FUNCTION get_product(
    p_product_id BIGINT
)
RETURNS TABLE (
    product_id BIGINT,
    product_name VARCHAR(150),
    barcode VARCHAR(48),
    price INT,
    bought_price INT,
    category VARCHAR(100),
    quantity BIGINT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        p.product_id,
        p.product_name,
        p.barcode,
        p.price,
        p.bought_price,
        p.category,
        COALESCE(s.quantity, 0),
        p.created_at
    FROM products AS p
    LEFT JOIN storage AS s
        ON s.product_id = p.product_id
    WHERE p.product_id = p_product_id;
$$;


-- =====================================================
-- 3. GET ALL PRODUCTS
-- Returns every product + stock quantity
-- =====================================================

CREATE OR REPLACE FUNCTION get_all_products()
RETURNS TABLE (
    product_id BIGINT,
    product_name VARCHAR(150),
    barcode VARCHAR(48),
    price INT,
    bought_price INT,
    category VARCHAR(100),
    quantity BIGINT,
    created_at TIMESTAMPTZ
)
LANGUAGE sql
STABLE
AS $$
    SELECT
        p.product_id,
        p.product_name,
        p.barcode,
        p.price,
        p.bought_price,
        p.category,
        COALESCE(s.quantity, 0),
        p.created_at
    FROM products AS p
    LEFT JOIN storage AS s
        ON s.product_id = p.product_id
    ORDER BY p.product_id;
$$;


-- =====================================================
-- 4. UPDATE PRODUCT
-- Updates product information, not stock quantity
-- =====================================================
CREATE OR REPLACE FUNCTION update_product(
    p_product_id BIGINT,
    p_product_name VARCHAR(150),
    p_barcode VARCHAR(48),
    p_price INT,
    p_bought_price INT,
    p_category VARCHAR(100)
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_price < 0 OR p_bought_price < 0 THEN
        RAISE EXCEPTION 'Prices cannot be negative';
    END IF;

    UPDATE products
    SET
        product_name = p_product_name,
        barcode = p_barcode,
        price = p_price,
        bought_price = p_bought_price,
        category = p_category
    WHERE product_id = p_product_id;

    RETURN FOUND;
END;
$$;


-- =====================================================
-- 5. UPDATE PRODUCT STOCK
-- Changes inventory quantity independently
-- =====================================================

CREATE OR REPLACE FUNCTION update_product_quantity(
    p_product_id BIGINT,
    p_quantity BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_quantity < 0 THEN
        RAISE EXCEPTION 'Quantity cannot be negative';
    END IF;

    UPDATE storage
    SET quantity = p_quantity
    WHERE product_id = p_product_id;

    RETURN FOUND;
END;
$$;

-- =====================================================
-- 6. DELETE PRODUCT
-- Deletes inventory row, then product
-- =====================================================

CREATE OR REPLACE FUNCTION delete_product(
    p_product_id BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM products
    WHERE product_id = p_product_id;

    RETURN FOUND;
END;
$$;