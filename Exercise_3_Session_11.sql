CREATE TABLE products
(
    product_id   SERIAL PRIMARY KEY,
    product_name VARCHAR(100),
    stock        INT,
    price        NUMERIC(10, 2)
);

CREATE TABLE orders
(
    order_id      SERIAL PRIMARY KEY,
    customer_name VARCHAR(100),
    total_amount  NUMERIC(10, 2),
    created_at    TIMESTAMP DEFAULT NOW()
);

CREATE TABLE order_items
(
    order_item_id SERIAL PRIMARY KEY,
    order_id      INT REFERENCES orders (order_id),
    product_id    INT REFERENCES products (product_id),
    quantity      INT,
    subtotal      NUMERIC(10, 2)
);

INSERT INTO products (product_name, stock, price)
VALUES ('Laptop Dell', 10, 1500.00),
       ('Chuột Logitech', 20, 25.00),
       ('Bàn phím cơ Keychron', 15, 90.00),
       ('Màn hình LG 24 inch', 8, 200.00);

CREATE OR REPLACE PROCEDURE create_order(
    p_customer_name VARCHAR,
    p_items JSONB
)
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_order_id   INT;
    v_item       JSONB;
    v_product_id INT;
    v_quantity   INT;
    v_price      NUMERIC(10, 2);
    v_stock      INT;
    v_total      NUMERIC(10, 2) := 0;
BEGIN

    -- Tạo order
    INSERT INTO orders(customer_name, total_amount)
    VALUES (p_customer_name, 0)
    RETURNING order_id INTO v_order_id;

    -- Duyệt từng sản phẩm
    FOR v_item IN
        SELECT * FROM JSONB_ARRAY_ELEMENTS(p_items)
        LOOP

            v_product_id := (v_item ->> 'product_id')::INT;
            v_quantity := (v_item ->> 'quantity')::INT;

            -- Lock row và kiểm tra tồn kho
            SELECT stock, price
            INTO v_stock, v_price
            FROM products
            WHERE product_id = v_product_id
                FOR UPDATE;

            IF v_stock < v_quantity THEN
                RAISE EXCEPTION
                    'Product % only has % items in stock',
                    v_product_id,
                    v_stock;
            END IF;

            -- Trừ tồn kho
            UPDATE products
            SET stock = stock - v_quantity
            WHERE product_id = v_product_id;

            -- Thêm order item
            INSERT INTO order_items(order_id,
                                    product_id,
                                    quantity,
                                    subtotal)
            VALUES (v_order_id,
                    v_product_id,
                    v_quantity,
                    v_price * v_quantity);

            v_total := v_total + (v_price * v_quantity);

        END LOOP;

    -- Cập nhật tổng tiền
    UPDATE orders
    SET total_amount = v_total
    WHERE order_id = v_order_id;

EXCEPTION
    WHEN OTHERS THEN
        RAISE;
END;
$$;

CALL create_order(
        'Nguyen Van A',
        '[
          {
            "product_id": 1,
            "quantity": 2
          },
          {
            "product_id": 2,
            "quantity": 1
          }
        ]'
     );


