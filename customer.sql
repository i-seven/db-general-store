CREATE OR REPLACE FUNCTION create_customer(
    p_fullname VARCHAR(100),
    p_phone_number VARCHAR(25)
)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_customer_id INT;
BEGIN
    INSERT INTO customers (fullname, phone_number)
    VALUES (p_fullname, p_phone_number)
    RETURNING customer_id INTO v_customer_id;

    RETURN v_customer_id;
END;
$$;
CREATE OR REPLACE FUNCTION update_customer(
    p_customer_id INT,
    p_fullname VARCHAR(100),
    p_phone_number VARCHAR(25)
)
RETURNS customers
LANGUAGE plpgsql
AS $$
DECLARE
    v_customer customers%ROWTYPE;
BEGIN
    UPDATE customers
    SET
        fullname = p_fullname,
        phone_number = p_phone_number
    WHERE customer_id = p_customer_id
    RETURNING * INTO v_customer;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Customer % not found', p_customer_id;
    END IF;

    RETURN v_customer;
END;
$$;
CREATE OR REPLACE FUNCTION delete_customer(
    p_customer_id INT
)
RETURNS INT
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM customers
    WHERE customer_id = p_customer_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Customer % not found', p_customer_id;
    END IF;

    RETURN p_customer_id;
END;
$$;