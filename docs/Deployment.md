# EPIP Deployment
This document covers how EPIP has been deployed and run — developed locally first, then deployed to Google Cloud Platform for testing, and currently run locally again for demo purposes due to lost SSH access.

## Local Development
EPIP was originally built and iterated on using a local n8n instance. All core workflow logic — Drive polling, checksum validation, AI classification, chunking, embedding, and storage — was developed and debugged locally before being deployed to the cloud.

## Google Cloud Platform Deployment
Once the workflow was functional locally, it was deployed to a Google Compute Engine VM for further testing.

| Detail | Value |
|---|---|
| Service | Google Compute Engine (VM instance) |
| Instance Name | `epip-server` |
| Zone | `asia-south1-a` |
| OS | Ubuntu |
| n8n Installation | Direct `npm install n8n` on the VM (no containerization) |

n8n was installed directly on the VM using npm rather than Docker, and run as a standard n8n instance connected to Google Drive, Google Gemini, and Supabase. The full ingestion pipeline — Drive sync, checksum validation, AI classification, embedding, and vector storage — was tested and validated while running on this instance.

> **Note:** Google Drive OAuth requires a valid HTTPS redirect URI, and the GCP VM's raw external IP/port did not satisfy this requirement. **ngrok** was used to create a public HTTPS tunnel to the VM's n8n instance, providing a working redirect URI for OAuth to complete successfully.

> **Note:** PostgreSQL is not a separately hosted database — the document registry tables live in Supabase's built-in Postgres instance, the same instance that hosts the pgvector-backed vector store. Both the relational registry data and the vector embeddings are managed through Supabase.

> **Note:** The VM's external IP is not currently active, and SSH access to the instance is presently unavailable. As a result, the live demo below runs on a local n8n instance instead, using the same workflow export and credentials originally used on GCP.

## Local Deployment (Current Demo Environment)
For demo and walkthrough purposes, the same n8n workflow is now run locally.

### Setup Steps

```bash
npm install n8n -g
n8n 
```

This starts n8n at `http://localhost:5678`.

### Configuration
1. Import the exported workflow JSON (originally used on the GCP instance) into the local n8n editor.
2. Reconnect credentials for:
   - Google Drive OAuth
   - Google Gemini API
   - Supabase (URL + service role key) — used for both the vector store and the Postgres-based document registry
3. Confirm the stored page token and document registry are still accessible (Supabase remains cloud-hosted regardless of where n8n itself runs).

> **Note:** If Google Drive OAuth was originally configured with a redirect URI tied to the GCP VM's address, this will need to be updated to a `localhost` redirect URI in the Google Cloud Console before OAuth will complete successfully in the local environment.

> Supabase's connection pooler/Postgres connection details are used within n8n's Postgres-type nodes (e.g., for the document registry queries), sourced from the same Supabase project rather than a separate database.

## Deployment History Summary
- **Development:** Built and iterated on locally using n8n first.
- **Cloud deployment:** Deployed to Google Compute Engine VM (`epip-server`, `asia-south1-a`, Ubuntu), n8n installed via npm, for further testing.
- **Current status:** GCP VM's external IP/SSH access is inactive; the workflow has been moved back to a local n8n instance using the original workflow export and credentials for demo purposes.
- **Data layer:** Supabase is the sole data platform — it hosts both the pgvector vector store and the Postgres-based document registry — and remains cloud-hosted regardless of where n8n itself runs.