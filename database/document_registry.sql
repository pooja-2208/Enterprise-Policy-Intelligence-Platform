CREATE TABLE document_registry (
    file_id TEXT PRIMARY KEY,
    file_name TEXT NOT NULL,
    checksum TEXT,
    modified_time TIMESTAMPTZ,
    last_indexed_at TIMESTAMPTZ DEFAULT NOW(),
    chunk_count INTEGER,
    status TEXT
);
