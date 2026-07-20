# Enterprise Policy Intelligence Platform (EPIP)
An AI-powered enterprise policy search platform built using n8n, Google Gemini, Supabase Vector Database, PostgreSQL, and Google Cloud.

## Project Overview
- Enterprise Policy Intelligence Platform (EPIP) is an AI-powered enterprise knowledge retrieval system designed to automate the ingestion, synchronization, indexing, and retrieval of organizational policy documents.
- The platform continuously monitors enterprise policy documents stored in Google Drive, detects newly added, modified, and deleted documents, generates vector embeddings using Google Gemini, and stores them in a Supabase Vector Database for semantic search.
- Employees can interact with EPIP through an AI-powered conversational assistant that retrieves the most relevant policy content and generates citation-backed responses based solely on the organization's approved policy documents.
- EPIP eliminates manual policy lookup, reduces repetitive support requests, and improves compliance by providing fast, accurate, and source-grounded answers.

## Business Problem Statement
- Large enterprises manage hundreds of policy documents covering Human Resources, Information Security, Compliance, Data Governance, IT Operations, Third-Party Access, Travel, Procurement, and Employee Conduct. These documents are typically distributed across multiple repositories such as Google Drive, SharePoint, Confluence, internal portals, and departmental document management systems.
- As organizations grow, employees spend significant time searching for the correct policy, identifying the latest approved version, and interpreting policy requirements. This often requires assistance from HR, Compliance, Legal, Information Security, or IT teams, resulting in repetitive support requests, inconsistent policy interpretation, reduced productivity, and increased compliance and audit risks.

## System Architecture
EPIP is built using four core layers that work together to automate enterprise policy management.
### Document Ingestion Layer
Continuously monitors Google Drive for policy document changes and processes newly added, modified, and deleted files.
### AI Processing Layer
Extracts text from policy documents, validates whether they are enterprise policies, splits them into smaller chunks, and generates vector embeddings using Google Gemini.
### Knowledge Storage Layer
Stores document embeddings in Supabase Vector Database and maintains document metadata and synchronization state in PostgreSQL.
### Conversational AI Layer
Allows employees to ask policy-related questions in natural language and returns accurate, citation-backed responses using semantic search.

## Workflow Evolution
The project was developed in multiple stages, with each version improving the overall functionality and reliability of the platform.
### EPIP v1
The first version focused on building the document ingestion pipeline. It automatically downloaded policy documents from Google Drive, extracted their content, generated embeddings, and stored them in the vector database.
### EPIP v2
The second version introduced document registry management and MD5 checksum validation to identify existing documents, detect updates, and prevent duplicate embeddings.
### EPIP v3
The ingestion pipeline was redesigned to use the Google Drive Changes API, enabling efficient synchronization by processing only newly added, modified, and deleted documents instead of scanning the entire folder.
### EPIP v4
AI-based document classification was added to ensure that only enterprise policy documents are indexed. Files such as resumes and other unrelated documents are automatically excluded from the knowledge base.
### EPIP Chatbot
The final component is an AI-powered conversational assistant that allows employees to ask policy-related questions in natural language and receive accurate, citation-backed answers generated from the enterprise knowledge base. The chatbot has been tested against a range of question types to validate retrieval accuracy and citation grounding.

## Key Features
### Automated Policy Synchronization
- Continuously monitors Google Drive for policy document changes.
- Detects newly added, modified, and deleted policy documents.
- Performs incremental synchronization using Google Drive Changes API.
- Eliminates manual document uploads.
### Duplicate Detection
- Verifies document existence using the document registry.
- Compares MD5 checksums to detect document modifications.
- Prevents duplicate vector embeddings and unnecessary reprocessing.
### Intelligent Policy Validation
- Automatically distinguishes enterprise policy documents from unrelated files using Google Gemini.
- Prevents resumes, invoices, presentations, and non-policy documents from entering the knowledge base.
### Automatic Document Lifecycle Management
- Automatically processes newly added policy documents.
- Updates modified documents by replacing outdated vector embeddings.
- Removes deleted policy documents from the knowledge base.
- Maintains synchronization between Google Drive and the vector database.
### Enterprise Knowledge Base
- Extracts text from enterprise policy documents.
- Splits documents into semantic chunks.
- Generates vector embeddings using Google Gemini.
- Stores embeddings in the Supabase Vector Database for semantic retrieval.
### Enterprise Metadata Management
- Maintains document metadata in the document registry.
- Tracks synchronization state using Google Drive Page Tokens.
- Ensures document version consistency throughout the ingestion pipeline.
### AI-Powered Policy Assistant
- Supports natural language conversations.
- Retrieves relevant policy information using semantic search.
- Generates accurate, citation-backed responses.
- Grounds responses exclusively in approved enterprise policy documents.

## Technology Stack
| Category | Technology |
|-----------|------------|
| Workflow Automation | n8n |
| AI Models | Google Gemini Flash |
| Embedding Model | Google Gemini Embeddings |
| Vector Database | Supabase (pgvector) |
| Relational Database | PostgreSQL |
| Cloud Platform | Google Cloud Platform (GCP) |
| Enterprise Storage | Google Drive |
| Programming Languages | JavaScript, SQL |

## Built With
- Node.js (Latest LTS)
- n8n 
- PostgreSQL
- Supabase Project
- Google Cloud Project
- Google Drive API
- Google Gemini API

## Deployment
EPIP was deployed and tested on Google Cloud Platform (GCP), where the full ingestion and retrieval pipeline was validated end-to-end. The demo below is run on a local n8n instance for accessibility and ease of walkthrough.

## Design Notes
- A short delay buffer is used before writes to the Supabase Vector Store to avoid race conditions with Google Gemini embedding calls, which occasionally return empty vectors under rate limiting.

## Demo
**Ingestion Pipeline** — document upload, duplicate/version handling, and the AI classification gate rejecting non-policy files:
https://github.com/pooja-2208/Enterprise-Policy-Intelligence-Platform/raw/main/demo/EPIP_Ingestion_Demo.mp4

**Chatbot Assistant** — answering real policy questions with citations, and honestly declining when information isn't available:
https://github.com/pooja-2208/Enterprise-Policy-Intelligence-Platform/raw/main/demo/EPIP_Chatbot_Demo.mp4
## Results
EPIP successfully automates the ingestion, synchronization, and retrieval of enterprise policy documents through a centralized AI-powered knowledge platform. The system continuously synchronizes policy documents from Google Drive, prevents duplicate indexing using checksum validation, filters non-policy documents through AI-based classification, and maintains an up-to-date semantic knowledge base. Employees can retrieve accurate, citation-backed answers using natural language queries, reducing manual policy searches and improving access to organizational knowledge.

## Future Enhancements
- EPIP has been designed with scalability in mind, allowing additional enterprise capabilities to be integrated as the platform evolves. Future enhancements include implementing Role-Based Access Control (RBAC) to provide secure, access-controlled policy retrieval, integrating enterprise identity providers such as Microsoft Entra ID and Google Workspace for user authentication, and supporting additional enterprise repositories such as SharePoint and Confluence.
- The platform can also be extended with policy version management, audit logging, analytics dashboards, multi-language support, AI-powered policy summarization, enterprise approval workflows, and feedback-driven retrieval optimization to further improve usability, governance, and enterprise-wide knowledge management.

