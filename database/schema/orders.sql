-- orders are customizable, modified to the specific needs of the customer

CREATE TABLE orders (
    orderID INT IDENTITY(1,1) PRIMARY KEY,
    customer_id INT NOT NULL,
    order_date TIMESTAMP DEFAULT now(),
    total_amount DECIMAL(10, 2) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'order received',

    FOREIGN KEY (customer_id) REFERENCES customers(id),
    constraint chk_status 
    CHECK (status IN ('order received', 'pending', 'completed', 'cancelled')),
    formattedOrderID AS (
        CAST(YEAR(order_date) AS VARCHAR(4)) + '-' +
        RIGHT('0000' + CAST(orderID AS VARCHAR(9)), 4)
    )PERSISTED
);