-- records of projects

CREATE TABLE reports (
    reportID INT IDENTITY(1,1) PRIMARY KEY,
    title VARCHAR(100) NOT NULL,
    description TEXT,
    parameters JSONB,
    period_start DATE,
    period_end DATE,
    created_by INT NOT NULL REFERENCES users(userid),
    created_at TIMESTAMP DEFAULT now(),
    updated_at TIMESTAMP DEFAULT now() ON UPDATE now(),

    formattedReportID AS (
        CAST(YEAR(created_at) AS VARCHAR(4)) + '-' +
        RIGHT('0000' + CAST(reportID AS VARCHAR(9)), 4)
    )PERSISTED
);