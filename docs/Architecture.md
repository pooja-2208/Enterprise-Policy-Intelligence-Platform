# EPIP Architecture
This document describes the internal architecture of the Enterprise Policy Intelligence Platform (EPIP) as implemented in n8n, including the actual node-level workflow, the document registry schema, and key design decisions.

## Workflow Diagram
```mermaid
flowchart TD
    A[Schedule Trigger] --> B[Get Sync State]
    B --> C[Get Drive Changes]
    C --> D[Filter Drive Changes]
    D --> E[Loop Over Items]

    E -->|main 0: done| Z[Update Sync State]
    E -->|main 1: loop| F[Check Delete Event]

    F -->|main 0: is delete| G[Delete Existing Registry Record]
    F -->|main 0: is delete| G2[Delete Existing Chunks]
    G --> E
    G2 --> E

    F -->|main 1: not delete| M["Document Exists and Checksum Info"]
    F -->|main 1: not delete| N[Merge]
    M --> N
    N --> O["Document Exists?"]

    O -->|main 0: exists| J["Is Checksum Not Same?"]
    O -->|main 1: new file| P[File Download]

    J -->|main 0: changed| L[File Metadata]
    J -->|main 0: changed| K[Merge1]
    L --> K
    J -->|main 1: unchanged| E

    K --> P
    P --> Q[PDF Extraction]

    Q -->|main 0| R[Policy Classifier]
    Q -->|main 0| U[Merge2]
    R --> U

    S[Google Gemini Chat Model] -. ai_languageModel .-> R
    T[Structured Output Parser] -. ai_outputParser .-> R

    U --> V[Validate Enterprise Policy]
    V -->|main 0: passed| W[Wait]
    V -->|main 1: rejected| E

    W --> X[Supabase Vector Store]
    Y[Embeddings Google Gemini] -. ai_embedding .-> X
    AB[Default Data Loader] -. ai_document .-> X

    X --> AA[Insert or Update Rows in a Table]
    AA --> E
```

## Node-by-Node Flow
### Trigger and Sync Loop
- **Schedule Trigger** — runs the workflow on a recurring schedule.
- **Get Sync State** — reads the last stored Google Drive page token from the registry (hosted in Supabase's Postgres).
- **Get Drive Changes** — calls the Google Drive `changes` API using the stored page token to fetch only what has changed since the last run.
- **Filter Drive Changes** — filters the changes down to relevant files (e.g., scoped to the policy folder).
- **Loop Over Items** — the central loop controller for the whole run, with two distinct outputs: output 0 fires once, after every item has been processed, and feeds into **Update Sync State**; output 1 fires once per item and feeds into **Check Delete Event**. Every processing branch in the workflow (deletes, unchanged files, skipped files, rejected classifications, successful inserts) loops back into this node to pull the next item, rather than looping back into any earlier step.
- **Update Sync State** — runs once at the end of the batch (from Loop Over Items' "done" output), persisting the new page token / sync checkpoint for the next scheduled run.

### Delete Handling
- **Check Delete Event** — per-item branch point: output 0 routes deleted files to cleanup, output 1 routes everything else to the existence/checksum checks.
- **Delete Existing Registry Record** and **Delete Existing Chunks** — run in parallel for a deleted file, removing its entry from the registry and its embeddings from Supabase respectively. Both loop back into **Loop Over Items**.

### Change Detection
- **Document Exists and Checksum Info** / **Merge** — looks up the file in the registry and merges the result back into the item's data.
- **Document Exists?** — output 0 (file already tracked) routes to **Is Checksum Not Same?** for a checksum comparison; output 1 (new file, not yet tracked) skips the checksum check entirely and routes straight to **File Download**.
- **Is Checksum Not Same?** — output 0 (checksum changed) routes to **File Metadata** / **Merge1** for reprocessing; output 1 (checksum unchanged) loops straight back to **Loop Over Items**, skipping the file.
- **File Metadata** / **Merge1** — gathers file metadata (name, modified time, etc.) before download, then proceeds to **File Download**.

### Extraction and Classification
- **File Download** — downloads the file content from Google Drive.
- **PDF Extraction** — extracts raw text from the PDF, feeding it in parallel into both **Policy Classifier** and **Merge2**.
- **Policy Classifier** — uses the **Google Gemini Chat Model** (with a **Structured Output Parser** for consistent structured results) to determine whether the document is genuinely an enterprise policy document, filtering out resumes, invoices, and other unrelated files.
- **Merge2** — merges the classification result back into the main flow.
- **Validate Enterprise Policy** — gates the flow based on the classification outcome: output 0 (passed) proceeds to **Wait**; output 1 (rejected) loops straight back to **Loop Over Items** without the document ever being embedded or registered.

### Embedding and Storage
- **Wait** — a delay buffer inserted before the vector store write to reduce race conditions where Gemini occasionally returns empty embedding vectors under rate limiting.
- **Supabase Vector Store** — writes document chunks and embeddings to the Supabase vector store, using **Embeddings Google Gemini** to generate the vectors and a **Default Data Loader** to prepare the chunked content.
- **Insert or Update Rows in a Table** — upserts the corresponding entry into the document registry, then loops back to **Loop Over Items** to process the next file.

## Knowledge Storage Layer
- **Supabase Vector Store (pgvector)**: embeddings are stored in the `policy_documents` table, queried via a `match_documents` function for semantic search.
- **Document Registry (Postgres, hosted in Supabase)**: tracks metadata and sync state per file in the `document_registry` table. This is not a separately hosted database — both tables live in the same Supabase project's built-in Postgres instance.

### Document Registry Schema
| Field | Purpose |
|---|---|
| `file_id` | Google Drive file identifier (primary reference) |
| `file_name` | Human-readable document name |
| `checksum` | Hash used to detect content changes |
| `modified_time` | Last modified timestamp from Google Drive |
| `last_indexed_at` | Timestamp of last successful embedding/index operation |
| `chunk_count` | Number of chunks generated for the document |
| `status` | Current sync/lifecycle status of the document |

## Design Decisions
**Why n8n instead of a custom backend?**
The entire pipeline — Drive polling, checksum comparison, AI classification, chunking, embedding, and storage — is orchestrated visually in n8n without a separate application server to maintain.

**Why a wait buffer before the Supabase write?**
Under rate limiting, Gemini occasionally returned empty embedding vectors, which caused `vector must have at least 1 dimension` errors on insert. The **Wait** node was added before **Supabase Vector Store** to reduce the frequency of this race condition, and was tested against a range of document and query types to confirm reliability.

**Why page-token-based sync over full folder scans?**
Using the Drive Changes API with a stored page token (via **Get Sync State** / **Update Sync State**) means each run only processes files that actually changed since the last checkpoint, rather than rescanning the entire folder every time.

**Why a classification gate before embedding?**
Running classification (**Policy Classifier**) before chunking and embedding avoids wasting embedding calls on non-policy files, and keeps the vector store limited to genuine enterprise policy content.

**Why Supabase for both vector storage and the registry?**
Using a single Supabase project for both the pgvector-backed vector store and the Postgres document registry avoids managing two separate database services — one connection, one project, less infrastructure to maintain.

## Retrieval Workflow
When a user submits a policy question:
1. The AI Assistant converts the query into an embedding.
2. The `match_documents()` function performs semantic similarity search.
3. Relevant document chunks are retrieved.
4. Gemini generates a citation-backed response using only the retrieved context.
5. The response is returned to the user.