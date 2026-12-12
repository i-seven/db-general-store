CREATE OR REPLACE FUNCTION set_stock_quantity(
    p_product_id BIGINT,
    p_quantity BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_quantity < 0 THEN
        RAISE EXCEPTION 'Quantity cannot be negative';
    END IF;

    UPDATE storage
    SET quantity = p_quantity
    WHERE product_id = p_product_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Storage record for product % not found',
            p_product_id;
    END IF;

    RETURN p_quantity;
END;
$$;

CREATE OR REPLACE FUNCTION add_stock(
    p_product_id BIGINT,
    p_quantity BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_new_quantity BIGINT;
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be greater than zero';
    END IF;

    UPDATE storage
    SET quantity = quantity + p_quantity
    WHERE product_id = p_product_id
    RETURNING quantity INTO v_new_quantity;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Storage record for product % not found',
            p_product_id;
    END IF;

    RETURN v_new_quantity;
END;
$$;


CREATE OR REPLACE FUNCTION remove_stock(
    p_product_id BIGINT,
    p_quantity BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_new_quantity BIGINT;
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be greater than zero';
    END IF;

    UPDATE storage
    SET quantity = quantity - p_quantity
    WHERE product_id = p_product_id
      AND quantity >= p_quantity
    RETURNING quantity INTO v_new_quantity;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Product not found or insufficient stock for product %',
            p_product_id;
    END IF;

    RETURN v_new_quantity;
END;
$$;

CREATE OR REPLACE FUNCTION decrease_stock(
    p_product_id BIGINT,
    p_quantity BIGINT
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be positive';
    END IF;

    UPDATE storage
    SET quantity = quantity - p_quantity
    WHERE product_id = p_product_id
      AND quantity >= p_quantity;

    RETURN FOUND;
END;
$$;