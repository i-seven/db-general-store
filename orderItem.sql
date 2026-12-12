CREATE OR REPLACE FUNCTION create_order_item(
    p_product_id BIGINT,
    p_barcode VARCHAR(48),
    p_receipt_id BIGINT,
    p_quantity INTEGER
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_product_price INT;
    v_stock_quantity BIGINT;
    v_order_item_id BIGINT;
    v_total_price BIGINT;
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be greater than zero';
    END IF;

    -- Get product price and lock its inventory row
    SELECT p.price, s.quantity
    INTO v_product_price, v_stock_quantity
    FROM products p
    INNER JOIN storage s
        ON s.product_id = p.product_id
    WHERE p.product_id = p_product_id
      AND p.barcode = p_barcode
    FOR UPDATE OF s;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Product not found or storage record missing';
    END IF;

    IF v_stock_quantity < p_quantity THEN
        RAISE EXCEPTION
            'Insufficient stock. Available: %, Requested: %',
            v_stock_quantity, p_quantity;
    END IF;

    -- Deduct inventory
    UPDATE storage
    SET quantity = quantity - p_quantity
    WHERE product_id = p_product_id;

    -- Calculate line total
    v_total_price := v_product_price::BIGINT * p_quantity;

    -- Insert order item
    INSERT INTO order_items (
        receipt_id,
        product_id,
        products_quantity,
        unit_price
    )
    VALUES (
        p_receipt_id,
        p_product_id,
        p_quantity,
        v_product_price
    )
    RETURNING order_item_id INTO v_order_item_id;

    -- Update receipt total
    UPDATE receipts
    SET total_receipt_price = total_receipt_price + v_total_price
    WHERE receipt_id = p_receipt_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receipt % not found', p_receipt_id;
    END IF;

    RETURN v_order_item_id;
END;
$$;
CREATE OR REPLACE FUNCTION update_order_item(
    p_order_item_id BIGINT,
    p_quantity INTEGER
)
RETURNS order_items
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_item order_items%ROWTYPE;
    v_product_id BIGINT;
    v_old_quantity INTEGER;
    v_difference INTEGER;
    v_stock_quantity BIGINT;
    v_price_difference BIGINT;
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be greater than zero';
    END IF;

    -- Find the product associated with this order item.
    -- This initial read does not lock the order item.
    SELECT product_id
    INTO v_product_id
    FROM order_items
    WHERE order_item_id = p_order_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Order item % not found', p_order_item_id;
    END IF;

    -- Lock inventory first to keep lock ordering consistent
    -- with create_order_item().
    SELECT quantity
    INTO v_stock_quantity
    FROM storage
    WHERE product_id = v_product_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Storage record not found for product %', v_product_id;
    END IF;

    -- Lock the order item
    SELECT *
    INTO v_order_item
    FROM order_items
    WHERE order_item_id = p_order_item_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Order item % not found', p_order_item_id;
    END IF;

    -- Ensure the product association did not change
    IF v_order_item.product_id <> v_product_id THEN
        RAISE EXCEPTION
            'Order item product changed; retry the operation';
    END IF;

    v_old_quantity := v_order_item.products_quantity;

    -- Calculate the quantity difference
    v_difference := p_quantity - v_old_quantity;

    -- Positive difference means more stock is needed
    IF v_difference > 0 AND v_stock_quantity < v_difference THEN
        RAISE EXCEPTION
            'Insufficient stock. Available: %, Additional required: %',
            v_stock_quantity, v_difference;
    END IF;

    -- Adjust inventory
    UPDATE storage
    SET quantity = quantity - v_difference
    WHERE product_id = v_product_id;

    -- Calculate the change in receipt price
    v_price_difference :=
        v_difference::BIGINT * v_order_item.unit_price;

    -- Update order item
    UPDATE order_items
    SET products_quantity = p_quantity
    WHERE order_item_id = p_order_item_id
    RETURNING * INTO v_order_item;

    -- Update receipt total
    UPDATE receipts
    SET total_receipt_price =
        total_receipt_price + v_price_difference
    WHERE receipt_id = v_order_item.receipt_id;

    RETURN v_order_item;
END;
$$;

CREATE OR REPLACE FUNCTION delete_order_item(
    p_order_item_id BIGINT
)
RETURNS BIGINT
LANGUAGE plpgsql
AS $$
DECLARE
    v_order_item order_items%ROWTYPE;
    v_product_id BIGINT;
BEGIN
    -- Find the product first
    SELECT product_id
    INTO v_product_id
    FROM order_items
    WHERE order_item_id = p_order_item_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Order item % not found', p_order_item_id;
    END IF;

    -- Lock inventory
    PERFORM 1
    FROM storage
    WHERE product_id = v_product_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Storage record not found for product %', v_product_id;
    END IF;

    -- Lock and retrieve the order item
    SELECT *
    INTO v_order_item
    FROM order_items
    WHERE order_item_id = p_order_item_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'Order item % not found', p_order_item_id;
    END IF;

    -- Return quantity to inventory
    UPDATE storage
    SET quantity = quantity + v_order_item.products_quantity
    WHERE product_id = v_order_item.product_id;

    -- Remove its price from the receipt
    UPDATE receipts
    SET total_receipt_price =
        total_receipt_price - v_order_item.total_price
    WHERE receipt_id = v_order_item.receipt_id;

    -- Delete order item
    DELETE FROM order_items
    WHERE order_item_id = p_order_item_id;

    RETURN p_order_item_id;
END;
$$;