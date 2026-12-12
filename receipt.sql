CREATE OR REPLACE FUNCTION create_receipt(
    p_customer_id INT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_receipt_id BIGINT;
BEGIN
    INSERT INTO receipts (
        customer_id,
        total_receipt_price
    )
    VALUES (
        p_customer_id,
        0
    )
    RETURNING receipt_id INTO v_receipt_id;

    RETURN v_receipt_id;
END;
$$;
CREATE OR REPLACE FUNCTION update_receipt_customer(
    p_receipt_id BIGINT,
    p_customer_id INT
)
RETURNS receipts
LANGUAGE plpgsql
AS $$
DECLARE
    v_receipt receipts%ROWTYPE;
BEGIN
    UPDATE receipts
    SET customer_id = p_customer_id
    WHERE receipt_id = p_receipt_id
    RETURNING * INTO v_receipt;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receipt % not found', p_receipt_id;
    END IF;

    RETURN v_receipt;
END;
$$;
CREATE OR REPLACE FUNCTION delete_receipt(
    p_receipt_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_item RECORD;
BEGIN
    -- Check that the receipt exists
    PERFORM 1
    FROM receipts
    WHERE receipt_id = p_receipt_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receipt % not found', p_receipt_id;
    END IF;

    -- Restore the inventory for every item
    FOR v_item IN
        SELECT product_id, products_quantity
        FROM order_items
        WHERE receipt_id = p_receipt_id
        ORDER BY product_id
    LOOP
        UPDATE storage
        SET quantity = quantity + v_item.products_quantity
        WHERE product_id = v_item.product_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Storage record missing for product %',
                v_item.product_id;
        END IF;
    END LOOP;

    -- Deleting the receipt automatically deletes its order items
    DELETE FROM receipts
    WHERE receipt_id = p_receipt_id;

    RETURN p_receipt_id;
END;
$$;
CREATE OR REPLACE FUNCTION get_receipt_info(
    p_receipt_id BIGINT
)
RETURNS TABLE (
    receipt_id BIGINT,
    customer_id INT,
    customer_name TEXT,
    customer_phone TEXT,
    total_receipt_price BIGINT
)
LANGUAGE sql
AS $$
    SELECT
        r.receipt_id,
        c.customer_id,
        c.fullname::TEXT,
        c.phone_number::TEXT,
        r.total_receipt_price::BIGINT
    FROM receipts r
    JOIN customers c
        ON c.customer_id = r.customer_id
    WHERE r.receipt_id = p_receipt_id;
$$;
CREATE OR REPLACE FUNCTION get_receipt_items(
    p_receipt_id BIGINT
)
RETURNS TABLE (
    order_item_id BIGINT,
    product_id BIGINT,
    product_name TEXT,
    barcode TEXT,
    category TEXT,
    quantity INTEGER,
    unit_price BIGINT,
    item_total BIGINT
)
LANGUAGE sql
AS $$
    SELECT
        oi.order_item_id,
        p.product_id,
        p.product_name::TEXT,
        p.barcode::TEXT,
        p.category::TEXT,
        oi.products_quantity,
        oi.unit_price::BIGINT,
        (oi.products_quantity * oi.unit_price)::BIGINT
    FROM order_items oi
    JOIN products p
        ON p.product_id = oi.product_id
    WHERE oi.receipt_id = p_receipt_id
    ORDER BY oi.order_item_id;
$$;