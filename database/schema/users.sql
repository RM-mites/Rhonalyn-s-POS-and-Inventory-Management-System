CREATE TABLE users (
    userid INT IDENTITY(1,1) PRIMARY KEY,
    lastname VARCHAR(50) NOT NULL,
    firstname VARCHAR(50) NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    role VARCHAR(20) NOT NULL DEFAULT 'user',
    created_at TIMESTAMP DEFAULT now(),
    updated_at TIMESTAMP DEFAULT now() ON UPDATE now(),

    formattedUserID AS (
        CAST(YEAR(created_at) AS VARCHAR(4)) + '-' +
        RIGHT('0000' + CAST(userid AS VARCHAR(9)), 4)
    )PERSISTED,
    formattedUsername AS (
        firstname + ' ' + lastname
    )PERSISTED

    constraint chk_role
    CHECK (role IN ('user', 'admin', 'cashier', 'inventory_manager'))
);