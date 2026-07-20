# EPIP Workflow Evolution
This document details how the EPIP ingestion pipeline evolved across versions, from a simple ingestion flow to a fully incremental, classification-gated, production-style pipeline — plus the separate conversational chatbot workflow.

## EPIP v1 — Basic Ingestion
**Workflows:** `EPIP_v1_Ingestion.json`
The first version was a simple, linear ingestion pipeline:
`Google Drive Trigger (fileCreated)` → `Download file` → `Extract from File (PDF)` → `Supabase Vector Store (insert)`
- Triggered on new file creation in the watched Google Drive folder.
- Extracted text from the PDF and generated embeddings via **Embeddings Google Gemini**, storing them directly into the `policy_documents` table via **Supabase Vector Store**.
- No duplicate detection, no update/delete handling, no registry — every triggered file was simply embedded and inserted.

## EPIP v2 — Duplicate Detection & Registry
**Workflow:** `EPIP_v2_Duplicate_Detection.json`
This version introduced the `document_registry` table and checksum-based change detection, along with handling for file updates and deletions.
- **New file path:** `Google Drive Trigger (fileCreated)` → `Select rows from a table` (check registry) → `If1: Document exists?` → `If2: Checksum same?` → (if new or changed) `Download file` → `Extract from File` → `Execute a SQL query` (delete any existing chunks for that file) → `Supabase Vector Store` → `Insert or update rows in a table` (upsert registry entry).
- **Update path:** A parallel `Google Drive Trigger1 (fileUpdated)` flow mirrored the same registry-check and re-embed logic, using `Execute a SQL query1` to delete stale chunks before re-inserting.
- **Deletion path:** A separate `Schedule Trigger for file deletion` ran periodically, using `Search files and folders` to list current Drive files, compared them against the `document_registry` table (`Select rows from a table2` + a **Code in JavaScript** diff), and deleted any registry/vector entries for files no longer present in Drive.
- This was the first version to prevent duplicate embeddings and correctly handle modified or removed files, but relied on polling-based triggers (`fileCreated`/`fileUpdated`) rather than a single unified change feed.

## EPIP v3 — Google Drive Changes API
**Workflow:** `EPIP_v3_Google_Drive_Changes_API.json`
This version replaced the polling-based triggers with the Google Drive `changes` API for efficient, incremental synchronization:
`Schedule Trigger` → `Execute a SQL query2` (read stored page token from `sync_state`) → `HTTP Request1` (call `drive/v3/changes` with the page token) → `Code in JavaScript` (filter changes to PDFs within the EPIP folder) → `Loop Over Items` → `If` (delete vs. not-delete branch) → checksum/registry checks → embed/insert or delete, finishing with `Execute a SQL query6` to update the stored page token (`sync_state`).
- Introduced page-token checkpointing (`sync_state` table), so each run only processes what changed since the last checkpoint instead of scanning the whole folder or relying on separate create/update triggers.
- Consolidated the create, update, and delete logic into a single loop-driven flow using `If1`/`If2` (document exists / checksum changed) and `Merge`/`Merge1` nodes to combine registry lookups with the incoming change data.
- Deletions were detected directly from the Changes API response (`removed` or `file.trashed` flags) rather than a separate polling comparison job.

## EPIP v4 — AI Classification Gate
**Workflow:** `EPIP_v4.json`
This version added an AI-based classification step before embedding, to ensure only genuine enterprise policy documents are indexed — filtering out resumes, invoices, meeting notes, and other unrelated files.
Building on v3's structure, the flow adds, after `File Download` → `PDF Extraction`:
`PDF Extraction` → **Policy Classifier** → **Merge2** → **Validate Enterprise Policy** → **Wait** → **Supabase Vector Store** → **Insert or update rows in a table**
- **Policy Classifier**: an `@n8n/n8n-nodes-langchain.agent` node running `gemini-3.1-flash-lite`, prompted with a detailed system prompt distinguishing enterprise policy documents (Information Security Policies, HR Policies, Codes of Conduct, SOPs, Governance Frameworks, etc.) from non-policy documents (resumes, invoices, meeting notes, presentations, contracts, etc.). It returns structured JSON: `is_policy`, `confidence`, `document_type`, and `reason`, enforced via a **Structured Output Parser**.
- **Validate Enterprise Policy**: an `If` node that only allows the document through when `is_policy` is `true` AND `confidence >= 0.8`. Documents that fail this gate loop back to `Loop Over Items` without being embedded or registered.
- **Wait**: the delay buffer added before the Supabase write to reduce race conditions from Gemini occasionally returning empty embedding vectors under rate limiting (see `Testing.md` for details).
- The rest of the pipeline (registry checks, checksum comparison, delete handling, page-token sync) carries over unchanged from v3.

This is the version that matches the current production pipeline described in `Architecture.md`.

## EPIP Chatbot — Conversational Assistant
**Workflow:** `EPIP_Chatbot.json`
A separate workflow implementing the employee-facing conversational assistant:
`When chat message received` → **Enterprise Policy Assistant** 

## Summary of Evolution
| Version | Key Addition |
|---|---|
| v1 | Basic ingestion: download → extract → embed → insert |
| v2 | Document registry, checksum-based duplicate detection, update/delete handling |
| v3 | Google Drive Changes API with page-token checkpointing; consolidated create/update/delete into one flow |
| v4 | AI classification gate (Policy Classifier + Validate Enterprise Policy) and Wait buffer before vector store writes |
| Chatbot | Separate conversational assistant workflow, grounded via Supabase retrieval tool with conversation memory |

## Design Note: Different Gemini Models for Classification vs. Chat
The **Policy Classifier** (v4) uses `gemini-3.1-flash-lite`, while the **Enterprise Policy LLM** in the chatbot workflow uses `gemini-2.5-flash` — a deliberate choice rather than an inconsistency. Splitting classification and chat traffic across two different models helps distribute API load and reduces the chance of hitting the same rate limit on both workloads simultaneously, complementing the other rate-limit mitigations described in `Testing.md` (the Wait buffer before Supabase writes) and observed during chatbot testing.