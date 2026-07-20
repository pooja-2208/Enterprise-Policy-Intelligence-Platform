CREATE TABLE sync_state (
    id INTEGER PRIMARY KEY,
    page_token TEXT NOT NULL,
    updated_at TIMESTAMP DEFAULT NOW()
);

INSERT INTO sync_state (id, page_token)
VALUES (1, '1456');
