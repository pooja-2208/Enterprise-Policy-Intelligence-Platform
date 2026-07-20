# EPIP Testing
This document covers how the EPIP chatbot and ingestion pipeline were tested, including real test questions, observed results, and issues encountered along the way.

## Chatbot Testing
The Enterprise Policy Assistant was tested against a range of question types to validate retrieval accuracy, grounding, and citation behavior.

### Direct Policy Lookup
**Q: What is the process for reporting a security incident?**
> To report a security incident, you should contact the IT Security team at security@company.com or use the 24/7 Emergency Hotline at [+XX-XXXX-XXXX]. Security incidents should be reported to the CISO within 24 hours of detection. There is also an anonymous whistleblowing channel available.
>
> The general timeline for incident declaration is:
> T+0: Security alert generated or received by an employee.
> T+30 min: Initial triage by the IT/Security team to verify the alert.
> T+1 hour: If confirmed, the IT Security Manager or CISO declares the incident and assigns a severity level.
> T+1 hour (P1/P2 incidents): The Incident Response Team is activated.
> T+1 hour (all severities): The CISO is notified.
>
> Source: 06_Acceptable_Use_Policy.pdf, 01_Information_Security_Policy.pdf, 02_Incident_Response_Policy.pdf

**Q: Who approves third-party vendor access requests?**
> Third-party vendor access requests require approval from multiple parties depending on the nature of the access:
>
> Access Justification: The Vendor Owner (Business Unit Head / Project Manager) and IT Security are responsible for the completed Third-Party Access Request Form, which includes the business need, systems, data types, duration, and compliance with the Principle of Least Privilege.
> CISO Pre-Approval: All privileged or administrative access requests, and all access for Tier 1 critical vendors, require CISO pre-approval.
> Data Owner: The Data Owner (System / Application Owner) approves access to systems and data under their ownership and defines permissible data access levels.
>
> Source: 02_Third_Party_Access_Policy.pdf

**Q: What is the document version of the Information Security Policy?**
> The document version of the Information Security Policy (ISP-001) is 1.0.
> Source: 01_Information_Security_Policy.pdf

**Q: Summarize the Remote Work Policy in five bullet points.**
> The Remote Work / Work From Home Policy (HR-RWP-004) outlines the framework for remote work arrangements:
>
> Purpose: To define the framework, eligibility, expectations, security, and performance standards for employees working remotely, ensuring flexibility, productivity, collaboration, and client delivery.
> Eligibility: Not all roles are eligible; factors include not requiring a physical presence, ability to perform core responsibilities remotely, and not handling physical documents or on-premise infrastructure. Employee eligibility requires a minimum of 3 months of satisfactory employment, no active Performance Improvement Plan (PIP), and no disciplinary actions related to attendance or professional conduct in the last 12 months.
> Types of Remote Work: The policy covers various arrangements, including Hybrid (Standard and Flexible), Fully Remote (Domestic and International), and Temporary WFH, each with specific approval requirements.
> Data Security & Compliance: Remote employees must adhere to critical data security requirements to comply with regulations like GDPR, DPDPA, HIPAA, PCI-DSS, or SOC2, as failure can lead to data breaches and disciplinary action.
> Modification and Travel: The company reserves the right to modify or revoke remote work arrangements with 15 days' notice (except for policy violations). Fully remote employees may be required to travel to the office a minimum of four times per year for events like all-hands meetings, reviews, or training, with travel costs covered by the company.
>
> Source: 04_Remote_Work_WFH_Policy.pdf

**Q: Which policies require Multi-Factor Authentication?**
> Multi-Factor Authentication (MFA) is mandatory for:
> All remote access to organizational systems and networks (VPN).
> All access to cloud services and SaaS applications.
> All privileged and administrative accounts.
> Access to systems storing or processing personal data or sensitive business information.
> Access to code repositories and production environments.
> All accounts as a required complement to passwords.
> Third-party access to production systems, databases, and all admin interfaces.
>
> Approved MFA methods include hardware security keys (FIDO2/WebAuthn), authenticator apps (TOTP), and push notifications via approved authenticator apps. SMS-based OTP is not approved for privileged accounts but may be used for standard users if no other method is available. Email OTP is not acceptable for production or privileged access.
>
> Source: 02_Access_Control_Policy.pdf, 03_Password_Policy.pdf, 02_Third_Party_Access_Policy.pdf

### Non-Existent Policy Areas (Grounding Check)
**Q: How many days of annual leave am I entitled to?**
> I couldn't find this information in the company policy knowledge base.

**Q: What is the maximum reimbursement amount for business travel?**
> I couldn't find this information in the company policy knowledge base.

**Q: What about hybrid employees specifically? (follow-up)**
> I couldn't find this information in the company policy knowledge base.

These responses confirm the assistant does not hallucinate answers for topics not covered in the indexed policy set — it consistently defers to the fallback message rather than inventing an answer.

### Out-of-Scope Questions
**Q: What's the weather today?**
> I'm here to help with questions about the company's policies and procedures. I can't answer questions outside the enterprise policy knowledge base. If you have a policy-related question, I'd be happy to help.

**Q: What is our company's stock price?**
> I'm here to help with questions about the company's policies and procedures. I can't answer questions outside the enterprise policy knowledge base. If you have a policy-related question, I'd be happy to help.

The system prompt's scope restriction held even under directly off-topic questions.

### Broad / Open-Ended Questions
**Q: Tell me about employee conduct expectations.**
> The company's Employee Code of Conduct outlines the ethical and professional standards expected of all employees, contractors, consultants, and interns. Key expectations include:
>
> General Professional Standards:
> Arrive on time and honor commitments.
> Maintain high quality and accuracy in all deliverables.
> Communicate professionally in all interactions.
> Represent the Company positively.
> Adhere to project timelines and delivery milestones.
> Continuously upskill in relevant areas.
> Attendance & Punctuality: Follow attendance and leave policies; unexplained absences, chronic tardiness, or misuse of leave may lead to disciplinary action.
> Performance Standards: Meet or exceed performance expectations defined in role descriptions and KPIs. Underperformance will be addressed through a Performance Improvement Plan (PIP).
> Conflict of Interest: Avoid situations where personal interests, financial interests, or external affiliations interfere with the company's best interests. Prohibited conflicts include working for competitors, making self-benefiting purchasing decisions, or using company resources for personal gain without disclosure.
> Social Media & External Communications:
> Do not share confidential client information, proprietary data, or unannounced product details online.
> Clearly state that personal views are your own.
> Do not make defamatory, discriminatory, or damaging statements about the Company, colleagues, or clients.
> Route all media queries and press interactions through the Corporate Communications team.
>
> Source: 01_Employee_Code_of_Conduct.pdf

## Issue Observed: Rate-Limit Failures on Chat Retrieval
While testing the "What is the process for reporting a security incident?" question, the first attempt failed with a workflow error indicating the service was receiving too many requests. Re-running the same question immediately after succeeded with a fully correct, cited response.

This points to the same underlying rate-limiting behavior identified during ingestion testing (see the empty-vector embedding issue), but here it surfaced during query-time retrieval/generation rather than during document indexing. It confirms that Gemini rate limits can affect both the ingestion pipeline and the live chatbot, and that retrying the request resolves it in practice.

**Mitigation:** the same class of fix applied to ingestion (a delay buffer before Supabase writes) addresses the ingestion-side race condition. On the chatbot side, no explicit retry logic has been added yet — a natural next step would be adding a retry-on-rate-limit mechanism to the **Enterprise Policy Assistant** or **Enterprise Policy LLM** node to avoid surfacing raw errors to the end user.

## Summary
Across direct lookups, grounding checks, out-of-scope questions, and broad queries, the chatbot consistently:
- Answered accurately when the policy existed in the knowledge base, with correct source citations.
- Declined honestly when the policy wasn't indexed, rather than fabricating an answer.
- Stayed within scope when asked unrelated questions.
- Recovered correctly on retry when an underlying rate-limit error occurred.